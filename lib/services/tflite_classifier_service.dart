import 'dart:async';
import 'dart:isolate';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../models/prediction_result.dart';
import '../utils/constants.dart';
import '../utils/image_helpers.dart';
import 'classifier_service.dart';

/// Implementasi ClassifierService menggunakan TensorFlow Lite di Isolate terpisah.
/// Interpreter dimuat sekali di background Isolate; komunikasi via SendPort/ReceivePort.
class TFLiteClassifierService implements ClassifierService {
  Isolate? _isolate;
  ReceivePort? _receivePort;
  SendPort? _workerSendPort;

  bool _initialized = false;
  int _nextRequestId = 0;
  final Map<int, Completer<PredictionResult>> _pending = {};

  @override
  bool get isInitialized => _initialized;

  @override
  Future<void> initialize() async {
    if (_initialized) return;

    // Muat byte model & label di main isolate (rootBundle tidak tersedia langsung di worker Isolate)
    final Uint8List modelBytes;
    try {
      final data = await rootBundle.load(kModelPath);
      modelBytes = data.buffer.asUint8List();
    } catch (e) {
      throw Exception(
        'Model TFLite tidak ditemukan di $kModelPath. '
        'Pastikan fruit_model.tflite sudah ditaruh di assets/model/. ($e)',
      );
    }

    final List<String> labels;
    try {
      final rawLabels = await rootBundle.loadString(kLabelsPath);
      labels = rawLabels
          .split(RegExp(r'\r?\n'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (labels.isEmpty) {
        throw Exception('File labels.txt kosong');
      }
    } catch (e) {
      throw Exception('Gagal memuat label model dari $kLabelsPath: $e');
    }

    final receivePort = ReceivePort();
    _receivePort = receivePort;

    final initCompleter = Completer<SendPort>();

    receivePort.listen((message) {
      if (message is SendPort) {
        if (!initCompleter.isCompleted) initCompleter.complete(message);
      } else if (message is _IsolateInitError) {
        if (!initCompleter.isCompleted) {
          initCompleter.completeError(Exception(message.error));
        }
      } else if (message is _InferenceResponse) {
        final completer = _pending.remove(message.id);
        if (completer == null || completer.isCompleted) return;
        if (message.error != null) {
          completer.completeError(Exception(message.error));
        } else {
          completer.complete(message.result!);
        }
      }
    });

    try {
      _isolate = await Isolate.spawn(
        _inferenceIsolateEntry,
        _IsolateInitMessage(
          replyPort: receivePort.sendPort,
          modelBytes: modelBytes,
          labels: labels,
          inputSize: kModelInputSize,
          inputMean: kInputMean,
          inputStd: kInputStd,
        ),
      );

      _workerSendPort = await initCompleter.future;
      _initialized = true;
    } catch (e) {
      dispose();
      throw Exception('Gagal memuat interpreter TFLite di Isolate: $e');
    }
  }

  @override
  Future<PredictionResult> classify(Uint8List imageBytes) {
    return _enqueueRequest(
      (id) => _InferenceRequest(id: id, imageBytes: imageBytes),
    );
  }

  @override
  Future<PredictionResult> classifyFrame(CameraFrameData frame) {
    return _enqueueRequest(
      (id) => _InferenceRequest(id: id, frame: frame),
    );
  }

  Future<PredictionResult> _enqueueRequest(
    _InferenceRequest Function(int id) buildRequest,
  ) {
    if (!_initialized || _workerSendPort == null) {
      return Future.error(Exception('Classifier TFLite belum siap'));
    }

    final id = _nextRequestId++;
    final completer = Completer<PredictionResult>();
    _pending[id] = completer;
    _workerSendPort!.send(buildRequest(id));
    return completer.future;
  }

  @override
  void dispose() {
    _workerSendPort?.send(const _ShutdownMessage());
    _workerSendPort = null;
    _initialized = false;

    for (final completer in _pending.values) {
      if (!completer.isCompleted) {
        completer.completeError(Exception('Classifier dihentikan'));
      }
    }
    _pending.clear();

    _receivePort?.close();
    _receivePort = null;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
  }
}

// --- Pesan komunikasi Isolate ---

class _IsolateInitMessage {
  final SendPort replyPort;
  final Uint8List modelBytes;
  final List<String> labels;
  final int inputSize;
  final double inputMean;
  final double inputStd;

  const _IsolateInitMessage({
    required this.replyPort,
    required this.modelBytes,
    required this.labels,
    required this.inputSize,
    required this.inputMean,
    required this.inputStd,
  });
}

class _IsolateInitError {
  final String error;
  const _IsolateInitError(this.error);
}

class _InferenceRequest {
  final int id;
  final Uint8List? imageBytes;
  final CameraFrameData? frame;

  const _InferenceRequest({
    required this.id,
    this.imageBytes,
    this.frame,
  });
}

class _InferenceResponse {
  final int id;
  final PredictionResult? result;
  final String? error;

  const _InferenceResponse({
    required this.id,
    this.result,
    this.error,
  });
}

class _ShutdownMessage {
  const _ShutdownMessage();
}

/// Entry point background Isolate: memuat interpreter sekali dan melayani inferensi.
void _inferenceIsolateEntry(_IsolateInitMessage initMsg) {
  final commandPort = ReceivePort();
  Interpreter? interpreter;

  try {
    interpreter = Interpreter.fromBuffer(initMsg.modelBytes);
    initMsg.replyPort.send(commandPort.sendPort);
  } catch (e) {
    initMsg.replyPort.send(_IsolateInitError(e.toString()));
    commandPort.close();
    return;
  }

  final inputTensor = interpreter.getInputTensor(0);
  final outputTensor = interpreter.getOutputTensor(0);
  final inputType = inputTensor.type;
  final outputType = outputTensor.type;
  final outputShape = outputTensor.shape;
  final numClasses = outputShape.last;

  commandPort.listen((message) {
    if (message is _ShutdownMessage) {
      interpreter?.close();
      commandPort.close();
      return;
    }

    if (message is _InferenceRequest) {
      try {
        final img.Image resized;
        if (message.imageBytes != null) {
          resized = decodeAndResizeBytes(
            message.imageBytes!,
            inputSize: initMsg.inputSize,
          );
        } else if (message.frame != null) {
          resized = decodeAndResizeCameraFrame(
            message.frame!,
            inputSize: initMsg.inputSize,
          );
        } else {
          throw Exception('Input gambar kosong');
        }

        // Siapkan buffer input sesuai tipe tensor model (float32 atau uint8)
        final Object inputBuffer = inputType == TensorType.uint8
            ? imageToUint8Tensor(resized, inputSize: initMsg.inputSize)
            : imageToFloat32Tensor(
                resized,
                inputSize: initMsg.inputSize,
                mean: initMsg.inputMean,
                std: initMsg.inputStd,
              ).buffer;

        // Siapkan buffer output [1, numClasses]
        final List<double> probs;
        if (outputType == TensorType.uint8) {
          final outputBuffer =
              List.generate(1, (_) => List<int>.filled(numClasses, 0));
          interpreter!.run(inputBuffer, outputBuffer);
          final params = outputTensor.params;
          probs = outputBuffer.first
              .map((v) => (v - params.zeroPoint) * params.scale)
              .toList();
        } else {
          final outputBuffer =
              List.generate(1, (_) => List<double>.filled(numClasses, 0.0));
          interpreter!.run(inputBuffer, outputBuffer);
          probs = outputBuffer.first;
        }

        // Petakan skor ke label & cari skor tertinggi
        final scores = <String, double>{};
        String bestLabel = initMsg.labels.first;
        double bestScore = -1.0;

        final limit = probs.length < initMsg.labels.length
            ? probs.length
            : initMsg.labels.length;
        for (int i = 0; i < limit; i++) {
          final label = initMsg.labels[i];
          final score = probs[i];
          scores[label] = score;
          if (score > bestScore) {
            bestScore = score;
            bestLabel = label;
          }
        }

        initMsg.replyPort.send(
          _InferenceResponse(
            id: message.id,
            result: PredictionResult(
              label: bestLabel,
              confidence: bestScore.clamp(0.0, 1.0),
              allScores: scores,
            ),
          ),
        );
      } catch (e) {
        initMsg.replyPort.send(
          _InferenceResponse(id: message.id, error: e.toString()),
        );
      }
    }
  });
}
