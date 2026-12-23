require('dotenv').config();

const express = require('express');
const cors = require('cors');
const technicianRoutes = require('./routes/technicianRoutes');

const app = express();
const PORT = Number(process.env.PORT) || 3000;

// إعداد CORS عشان الفرونت (زي Flutter Web أو أي أداة اختبار) يقدر يكلم السيرفر
const rawCorsOrigin = process.env.CORS_ORIGIN || '*';
const corsOptions =
  rawCorsOrigin === '*'
    ? { origin: '*' }
    : {
        origin: rawCorsOrigin.split(',').map((origin) => origin.trim()),
      };

app.use(cors(corsOptions));

// قراءة الـ JSON اللي بيجي في الـ Request Body
app.use(express.json());

// ربط مسارات الفنيين
app.use('/api/technicians', technicianRoutes);

// لو المستخدم طلب مسار مش موجود
app.use((req, res) => {
  res.status(404).json({
    success: false,
    message: `المسار ${req.method} ${req.originalUrl} غير موجود.`,
  });
});

// معالجة الأخطاء العامة (زي JSON مكتوب غلط أو خطأ غير متوقع في السيرفر)
app.use((err, req, res, next) => {
  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    return res.status(400).json({
      success: false,
      message: 'صيغة الـ JSON المرسلة غير صحيحة.',
    });
  }

  console.error('Server Error:', err);
  return res.status(500).json({
    success: false,
    message: 'حصل خطأ غير متوقع في السيرفر.',
  });
});

app.listen(PORT, () => {
  console.log(`Server is running on http://localhost:${PORT}`);
});
