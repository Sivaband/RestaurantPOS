import 'dart:async';

class PrintQueue {
  static final PrintQueue instance = PrintQueue._internal();

  PrintQueue._internal();

  final List<_PrintJob<dynamic>> _queue = [];
  bool _isProcessing = false;

  /// Enqueues a printing task to run sequentially.
  /// Returns a Future that completes when the task finishes execution.
  Future<T> enqueue<T>(Future<T> Function() task) {
    final completer = Completer<T>();
    _queue.add(_PrintJob<T>(task, completer));
    _processNext();
    return completer.future;
  }

  Future<void> _processNext() async {
    if (_isProcessing || _queue.isEmpty) return;
    _isProcessing = true;

    final job = _queue.removeAt(0);
    try {
      final result = await job.task();
      job.completer.complete(result);
    } catch (e) {
      job.completer.completeError(e);
    } finally {
      _isProcessing = false;
      // Trigger the next job in queue
      _processNext();
    }
  }
}

class _PrintJob<T> {
  final Future<T> Function() task;
  final Completer<T> completer;

  _PrintJob(this.task, this.completer);
}
