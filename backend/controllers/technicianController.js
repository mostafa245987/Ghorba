const {
  getTechnicianById,
  updateTechnicianFavorite,
} = require('../data/technicianStore');

// يتأكد إن الـ id عبارة عن رقم صحيح موجب (مثلاً 1 أو 2)
function parseTechnicianId(rawId) {
  if (typeof rawId !== 'string' || !/^\d+$/.test(rawId)) {
    return null;
  }

  const id = Number(rawId);
  if (!Number.isSafeInteger(id) || id <= 0) {
    return null;
  }

  return id;
}

// GET /api/technicians/:id
async function getTechnicianDetails(req, res, next) {
  try {
    const id = parseTechnicianId(req.params.id);

    if (id === null) {
      return res.status(400).json({
        success: false,
        message: 'رقم الفني غير صحيح. لازم يكون رقم صحيح أكبر من صفر.',
      });
    }

    const technician = await getTechnicianById(id);

    if (!technician) {
      return res.status(404).json({
        success: false,
        message: 'الفني غير موجود.',
      });
    }

    return res.status(200).json({
      success: true,
      data: technician,
    });
  } catch (error) {
    return next(error);
  }
}

// PATCH /api/technicians/:id/favorite
async function toggleTechnicianFavorite(req, res, next) {
  try {
    const id = parseTechnicianId(req.params.id);

    if (id === null) {
      return res.status(400).json({
        success: false,
        message: 'رقم الفني غير صحيح. لازم يكون رقم صحيح أكبر من صفر.',
      });
    }

    // الـ body اختياري: لو مبعوت فاضي نقلب الحالة، ولو فيه isFavorited لازم تكون boolean
    const body = req.body;
    let requestedState;

    if (body !== undefined) {
      if (typeof body !== 'object' || body === null || Array.isArray(body)) {
        return res.status(400).json({
          success: false,
          message: 'صيغة البيانات المرسلة غير صحيحة. ابعت JSON object.',
        });
      }

      if (Object.prototype.hasOwnProperty.call(body, 'isFavorited')) {
        if (typeof body.isFavorited !== 'boolean') {
          return res.status(400).json({
            success: false,
            message: 'قيمة isFavorited لازم تكون true أو false.',
          });
        }
        requestedState = body.isFavorited;
      }
    }

    const result = await updateTechnicianFavorite(id, requestedState);

    if (!result) {
      return res.status(404).json({
        success: false,
        message: 'الفني غير موجود.',
      });
    }

    return res.status(200).json({
      success: true,
      message: result.isFavorited
        ? 'تمت إضافة الفني للمفضلة'
        : 'تمت إزالة الفني من المفضلة',
      data: result,
    });
  } catch (error) {
    return next(error);
  }
}

module.exports = {
  getTechnicianDetails,
  toggleTechnicianFavorite,
};
