# HEX TRANSFER Windows App

هذه نسخة Windows فعلية من MVP: واجهة PySide6 تشغّل خادماً محلياً تلقائياً، تعرض عنوان الاتصال وToken، وتدير مجلد `shared` الذي يستطيع iPhone تنزيل ملفاته، ومجلد `received` للملفات الواردة.

## التشغيل من المصدر

من مجلد `windows`:

```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
python main.py
```

يبدأ الخادم تلقائياً عند فتح التطبيق. استخدم العنوان وToken الظاهرين في الواجهة. افتح المنفذ على Windows Firewall للشبكة الخاصة فقط عند الحاجة.

## الاختبارات

```powershell
python -m pytest tests -q
```

## إنشاء ملف EXE

```powershell
powershell -ExecutionPolicy Bypass -File .\build_windows.ps1
```

المخرج المتوقع:

```text
windows/dist/HEX_TRANSFER.exe
```

## API

- `GET /api/health`
- `GET /api/files`
- `GET /api/files/{name}`
- `POST /api/uploads/start`
- `PUT /api/uploads/{upload_id}?offset=N`
- `GET /api/uploads/{upload_id}/status`
- `POST /api/uploads/{upload_id}/complete`
- `DELETE /api/uploads/{upload_id}`
- `GET /api/history`

المسارات المحمية تتطلب `X-HEX-Token`. يظهر QR فعلي للاتصال، ويعلن Windows نفسه على الشبكة عبر `_hextransfer._tcp.local.`. يتم التحقق من الحجم وSHA-256 قبل نقل الملف من `partial` إلى `received`، وتسجل العمليات في SQLite.
