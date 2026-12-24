import nodemailer from 'nodemailer'

/**
 * Creates a Gmail SMTP sender for OTP verification emails.
 * Requires a Gmail address and a Google App Password (16 chars, no spaces).
 */
export function createGmailDeliver(env) {
  const user = (env.GMAIL_USER || '').trim()
  const pass = (env.GMAIL_APP_PASSWORD || '').replace(/\s+/g, '')
  if (!user || !pass) {
    throw new Error(
      'Missing Gmail configuration. Set GMAIL_USER and GMAIL_APP_PASSWORD in backend/.env',
    )
  }

  const fromName = (env.GMAIL_FROM_NAME || 'Ghorba | غربة').trim()
  const transporter = nodemailer.createTransport({
    host: 'smtp.gmail.com',
    port: 465,
    secure: true,
    auth: { user, pass },
    connectionTimeout: 10000,
    greetingTimeout: 10000,
    socketTimeout: 15000,
  })

  return async function deliverGmailOtp(challenge, code, meta = {}) {
    const to = (meta.email || '').trim().toLowerCase()
    if (!to) {
      throw new Error('Cannot send Gmail OTP without a recipient email address')
    }
    const isRegister = meta.purpose === 'register'
    const subject = `رمز التحقق الخاص بك في غربة: ${code}`
    const text = [
      'مرحباً بك في تطبيق غربة،',
      '',
      isRegister
        ? 'لإتمام إنشاء حسابك وتأكيد بريدك الإلكتروني، أدخل رمز التحقق التالي:'
        : 'لتسجيل الدخول إلى حسابك، أدخل رمز التحقق التالي:',
      '',
      `رمز التحقق: ${code}`,
      '',
      'صلاحية الرمز 5 دقائق فقط، ولا تشاركه مع أي شخص.',
      'لن يتم حفظ بريدك الإلكتروني في التطبيق إلا بعد إدخال هذا الرمز وتأكيده بنجاح.',
    ].join('\n')

    const html = `
      <div dir="rtl" style="font-family: Tahoma, Arial, sans-serif; background:#f6f7fb; padding:24px; color:#10233f;">
        <div style="max-width:480px; margin:0 auto; background:#ffffff; border-radius:16px; padding:24px; border:1px solid #e5e9f0;">
          <h2 style="margin:0 0 12px; color:#10233f;">تطبيق غربة</h2>
          <p style="margin:0 0 16px; font-size:15px; line-height:1.7;">
            ${isRegister
              ? 'لإتمام إنشاء حسابك وتأكيد بريدك الإلكتروني، أدخل رمز التحقق التالي:'
              : 'لتسجيل الدخول إلى حسابك، أدخل رمز التحقق التالي:'}
          </p>
          <div style="background:#f2f5fa; border-radius:12px; padding:16px; text-align:center; letter-spacing:8px; font-size:28px; font-weight:800; color:#c2410c; direction:ltr;">
            ${code}
          </div>
          <p style="margin:16px 0 0; font-size:13px; color:#526074; line-height:1.6;">
            صلاحية الرمز <strong>5 دقائق</strong> فقط، ولا تشاركه مع أي شخص.<br/>
            لن يتم حفظ بريدك الإلكتروني في الحساب إلا بعد إدخال الرمز وتأكيده بنجاح.
          </p>
        </div>
      </div>
    `

    await transporter.sendMail({
      from: `"${fromName.replace(/"/g, '')}" <${user}>`,
      to,
      subject,
      text,
      html,
    })
  }
}
