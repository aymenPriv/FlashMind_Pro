import 'dart:async';
import 'package:llama_flutter_android/llama_flutter_android.dart';

class LlmService {
  final LlamaController _controller = LlamaController();
  bool _loaded = false;
  bool _stopRequested = false;

  bool get isLoaded => _loaded;

  Future<void> loadModel(String modelPath) async {
    if (_loaded) return;
    await _controller.loadModel(modelPath: modelPath);
    _loaded = true;
  }

  // ─────────────────────────────────────────────
  //  streamGenerate
  //
  //  stopSequences  – list of strings that should
  //                   halt generation immediately.
  //  maxTokens      – hard cap on output tokens.
  // ─────────────────────────────────────────────
  Stream<String> streamGenerate(
      String prompt, {
        List<String> stopSequences = const [
          "<|im_end|>",
          "<|endoftext|>",
          "[END]",
        ],
        int maxTokens = 256,
      }) {
    if (!_loaded) throw Exception("Model not loaded");

    _stopRequested = false;

    // We wrap the raw controller stream in our own StreamController
    // so we can intercept tokens and enforce stop sequences / token cap.
    final outController = StreamController<String>();

    final StringBuffer accumulated = StringBuffer();
    int tokenCount = 0;

    // The longest stop-sequence length – used for look-ahead buffering.
    final int maxStopLen = stopSequences.isEmpty
        ? 0
        : stopSequences.map((s) => s.length).reduce((a, b) => a > b ? a : b);

    late StreamSubscription<String> sub;

    sub = _controller.generate(prompt: prompt).listen(
          (token) {
        if (_stopRequested) {
          sub.cancel();
          if (!outController.isClosed) outController.close();
          return;
        }

        accumulated.write(token);
        tokenCount++;

        final current = accumulated.toString();

        // ── Check stop sequences ──────────────────────
        bool hitStop = false;
        int stopIndex = current.length; // default: no stop found

        for (final seq in stopSequences) {
          final idx = current.indexOf(seq);
          if (idx != -1 && idx < stopIndex) {
            stopIndex = idx;
            hitStop = true;
          }
        }

        if (hitStop) {
          // Emit only the clean text before the stop token.
          // We need to figure out how many NEW characters to emit.
          // accumulated already has everything; the previous emission
          // covered everything up to (current.length - token.length).
          final previousLength = current.length - token.length;
          final safeText = current.substring(0, stopIndex);

          if (safeText.length > previousLength) {
            final newClean = safeText.substring(previousLength);
            if (newClean.isNotEmpty && !outController.isClosed) {
              outController.add(newClean);
            }
          }

          sub.cancel();
          _controller.stop(); // tell native layer to stop too
          if (!outController.isClosed) outController.close();
          return;
        }

        // ── Token cap ─────────────────────────────────
        if (tokenCount >= maxTokens) {
          // Emit whatever is safely buffered then stop.
          final previousLength = current.length - token.length;
          // Only emit the new token if it doesn't push us past a partial stop
          // sequence – safe to emit since no stop was found above.
          if (token.isNotEmpty && !outController.isClosed) {
            outController.add(token);
          }
          sub.cancel();
          _controller.stop();
          if (!outController.isClosed) outController.close();
          return;
        }

        // ── Partial stop-sequence buffering ───────────
        // If the tail of the accumulated buffer is a PREFIX of any stop
        // sequence, hold back up to maxStopLen chars so we don't emit
        // text that might be the start of a stop token.
        if (maxStopLen > 0) {
          final tail = current.length > maxStopLen
              ? current.substring(current.length - maxStopLen)
              : current;

          bool tailIsPartialStop = false;
          for (final seq in stopSequences) {
            for (int len = seq.length; len >= 1; len--) {
              if (tail.endsWith(seq.substring(0, len))) {
                tailIsPartialStop = true;
                break;
              }
            }
            if (tailIsPartialStop) break;
          }

          if (tailIsPartialStop) {
            // Hold: don't emit yet; wait for more tokens to confirm
            // whether this is actually a stop sequence.
            return;
          }
        }

        // ── Safe to emit ──────────────────────────────
        if (!outController.isClosed) {
          outController.add(token);
        }
      },
      onDone: () {
        // Flush any held-back buffer if stream ended without a stop token.
        // (Nothing extra needed since we emit token-by-token above.)
        if (!outController.isClosed) outController.close();
      },
      onError: (e) {
        if (!outController.isClosed) outController.addError(e);
        outController.close();
      },
      cancelOnError: true,
    );

    // Allow the caller to cancel via stop().
    outController.onCancel = () {
      sub.cancel();
    };

    return outController.stream;
  }

  Future<String> generate(String prompt) async {
    final buffer = StringBuffer();
    final completer = Completer<String>();
    streamGenerate(prompt).listen(
          (token) => buffer.write(token),
      onDone: () => completer.complete(buffer.toString()),
      onError: (e) => completer.completeError(e),
    );
    return completer.future;
  }

  Future<void> stop() async {
    _stopRequested = true;
    await _controller.stop();
  }

  Future<void> dispose() async {
    await _controller.dispose();
  }
}