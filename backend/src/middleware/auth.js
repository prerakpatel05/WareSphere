class HttpError extends Error {
  constructor(statusCode, message, details = null) {
    super(message);
    this.statusCode = statusCode;
    this.details = details;
  }
}

/**
 * Verifies the Firebase ID token from `Authorization: Bearer <token>` and
 * enforces that `users/{uid}` exists, has a valid role, and is active.
 */
function createAuthMiddleware({ auth, db }) {
  return async function authenticate(req, res, next) {
    try {
      if (!auth || !db) {
        return next(new HttpError(503, 'Firebase backend is not configured.'));
      }

      const header = req.headers.authorization || '';
      if (!header.startsWith('Bearer ')) {
        return next(new HttpError(401, 'Missing or malformed Authorization header.'));
      }
      const token = header.slice('Bearer '.length).trim();
      if (!token) {
        return next(new HttpError(401, 'Authentication token is empty.'));
      }

      let decoded;
      try {
        decoded = await auth.verifyIdToken(token);
      } catch (_) {
        return next(new HttpError(401, 'Invalid or expired Firebase ID token.'));
      }

      const uid = decoded && decoded.uid;
      if (!uid || typeof uid !== 'string') {
        return next(new HttpError(401, 'Token does not contain a valid user ID.'));
      }

      const userSnap = await db.collection('users').doc(uid).get();
      if (!userSnap.exists) {
        return next(new HttpError(403, 'User profile does not exist.'));
      }

      const data = userSnap.data() || {};
      const role = data.role;
      if (role !== 'admin' && role !== 'worker') {
        return next(new HttpError(403, 'User profile does not have a valid role.'));
      }

      const resolvedStatus =
        typeof data.status === 'string'
          ? data.status
          : data.isActive === true
          ? 'active'
          : 'inactive';
      const isActive = data.isActive === true && resolvedStatus === 'active';

      if (!isActive) {
        return next(
          new HttpError(
            403,
            resolvedStatus === 'pending'
              ? 'Account is pending administrator approval.'
              : 'Account is inactive.'
          )
        );
      }

      req.user = {
        uid,
        role,
        status: resolvedStatus,
        isActive,
        name: typeof data.name === 'string' ? data.name : '',
        email: typeof data.email === 'string' ? data.email : decoded.email || '',
        phone: typeof data.phone === 'string' ? data.phone : decoded.phone_number || null,
      };
      return next();
    } catch (err) {
      return next(err);
    }
  };
}

function requireRole(...allowedRoles) {
  return function roleGuard(req, res, next) {
    if (!req.user) {
      return next(new HttpError(401, 'Authentication required.'));
    }
    if (!allowedRoles.includes(req.user.role)) {
      return next(new HttpError(403, 'Insufficient permissions for this resource.'));
    }
    return next();
  };
}

module.exports = {
  HttpError,
  createAuthMiddleware,
  requireRole,
};
