import { Request, Response, NextFunction } from 'express';
import jwt from 'jsonwebtoken';
import { prisma } from '../config/database';
import { createError } from './errorHandler';

export interface AuthRequest extends Request {
  user?: {
    id: number;
    username: string;
    roleId: number;
    roleName: string;
    tenantId: number | null;
    companyId: number | null;
  };
}

export async function authenticate(
  req: AuthRequest,
  _res: Response,
  next: NextFunction
) {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader?.startsWith('Bearer ')) {
      return next(createError('No token provided. Please login.', 401));
    }

    const token = authHeader.substring(7);
    const secret = process.env.JWT_SECRET;
    if (!secret) throw new Error('JWT_SECRET not configured');

    let payload: any;
    try {
      payload = jwt.verify(token, secret);
    } catch {
      return next(createError('Invalid or expired token. Please login again.', 401));
    }

    // Verify user still exists and is active
    const user = await prisma.user.findUnique({
      where: { id: payload.userId },
      include: {
        role: true,
        companyAccess: {
          include: { company: true },
          orderBy: [{ isDefault: 'desc' }, { assignedAt: 'asc' }],
        },
      },
    });

    if (!user || user.status !== 'active') {
      return next(createError('Account not found or deactivated.', 401));
    }

    let companyId: number | null =
      typeof payload.companyId === 'number' ? payload.companyId : null;
    const headerCompanyId = req.headers['x-company-id'];
    if (typeof headerCompanyId === 'string' && /^\d+$/.test(headerCompanyId)) {
      companyId = Number(headerCompanyId);
    }

    if (!companyId) {
      companyId =
        user.companyAccess.find((access) => access.isDefault)?.companyId ??
        user.companyAccess[0]?.companyId ??
        null;
    }

    const access = companyId
      ? user.companyAccess.find((item) => item.companyId === companyId)
      : null;
    if (companyId && (!access || access.company.status !== 'active')) {
      return next(createError('Company not found or not accessible.', 403));
    }

    let effectiveRoleId = user.roleId;
    let effectiveRoleName = user.role.name;
    if (companyId) {
      const companyRole = await prisma.userCompanyRole.findUnique({
        where: { userId_companyId: { userId: user.id, companyId } },
        include: { role: true },
      });
      if (companyRole) {
        effectiveRoleId = companyRole.roleId;
        effectiveRoleName = companyRole.role.name;
      }
    }

    req.user = {
      id: user.id,
      username: user.username,
      roleId: effectiveRoleId,
      roleName: effectiveRoleName,
      tenantId: user.tenantId,
      companyId,
    };

    return next();
  } catch (err) {
    return next(err);
  }
}

export function authorize(...permissionStrings: string[]) {
  return async (req: AuthRequest, _res: Response, next: NextFunction) => {
    try {
      if (!req.user) {
        return next(createError('Authentication required.', 401));
      }

      // Super Administrator bypasses all permission checks
      if (req.user.roleName === 'Super Administrator') {
        return next();
      }

      if (permissionStrings.length === 0) return next();

      // Check if user's role has ANY of the required permissions
      const role = await prisma.role.findUnique({
        where: { id: req.user.roleId },
        include: {
          rolePermissions: {
            include: { permission: true },
          },
        },
      });

      if (!role) return next(createError('Role not found.', 403));

      const userPermissions = role.rolePermissions.map(
        (rp) => `${rp.permission.module}:${rp.permission.action}`
      );

      const hasPermission = permissionStrings.some((p) =>
        userPermissions.includes(p)
      );

      if (!hasPermission) {
        return next(
          createError(
            `Access denied. Required permissions: ${permissionStrings.join(' or ')}`,
            403
          )
        );
      }

      return next();
    } catch (err) {
      return next(err);
    }
  };
}
