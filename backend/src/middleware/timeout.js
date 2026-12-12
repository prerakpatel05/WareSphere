function createTimeoutMiddleware(timeoutMs) {
  return function requestTimeout(req, res, next) {
    let finished = false;
    const timer = setTimeout(() => {
      if (finished || res.headersSent) return;
      finished = true;
      res.status(504).json({
        error: 'Request timeout',
        message: `Request exceeded ${timeoutMs}ms limit.`,
      });
    }, timeoutMs);

    const cleanup = () => {
      finished = true;
      clearTimeout(timer);
    };

    res.on('finish', cleanup);
    res.on('close', cleanup);
    next();
  };
}

module.exports = { createTimeoutMiddleware };
