import { Request, Response, NextFunction } from 'express';
import { z } from 'zod';
import { prisma } from '../../config/database';
import { createError } from '../../middleware/errorHandler';
import type { AuthRequest } from '../../middleware/auth';

export async function listCategories(req: AuthRequest, res: Response, next: NextFunction) {
  try {
    const cats = await prisma.category.findMany({ where: { companyId: req.user!.companyId! }, orderBy: { name: 'asc' }, include: { children: true } });
    return res.json(cats);
  } catch (err) { return next(err); }
}

export async function createCategory(req: AuthRequest, res: Response, next: NextFunction) {
  try {
    const { name, parentId } = z.object({ name: z.string().min(1), parentId: z.number().optional() }).parse(req.body);
    const cat = await prisma.category.create({ data: { companyId: req.user!.companyId!, name, parentId: parentId || null } });
    return res.status(201).json(cat);
  } catch (err) { return next(err); }
}

export async function updateCategory(req: AuthRequest, res: Response, next: NextFunction) {
  try {
    const id = Number(req.params.id);
    const { name, isActive } = req.body;
    const cat = await prisma.category.updateMany({ where: { id, companyId: req.user!.companyId! }, data: { name, isActive } });
    if (cat.count === 0) return next(createError('Category not found.', 404));
    return res.json(await prisma.category.findUnique({ where: { id } }));
  } catch (err) { return next(err); }
}

export async function listBrands(req: AuthRequest, res: Response, next: NextFunction) {
  try {
    return res.json(await prisma.brand.findMany({ where: { companyId: req.user!.companyId!, isActive: true }, orderBy: { name: 'asc' } }));
  } catch (err) { return next(err); }
}

export async function createBrand(req: AuthRequest, res: Response, next: NextFunction) {
  try {
    const { name } = z.object({ name: z.string().min(1) }).parse(req.body);
    return res.status(201).json(await prisma.brand.create({ data: { companyId: req.user!.companyId!, name } }));
  } catch (err) { return next(err); }
}

export async function listUnits(req: AuthRequest, res: Response, next: NextFunction) {
  try {
    return res.json(await prisma.unit.findMany({ where: { companyId: req.user!.companyId!, isActive: true }, orderBy: { name: 'asc' } }));
  } catch (err) { return next(err); }
}

export async function createUnit(req: AuthRequest, res: Response, next: NextFunction) {
  try {
    const { name, abbreviation } = z.object({ name: z.string().min(1), abbreviation: z.string().optional() }).parse(req.body);
    return res.status(201).json(await prisma.unit.create({ data: { companyId: req.user!.companyId!, name, abbreviation } }));
  } catch (err) { return next(err); }
}
