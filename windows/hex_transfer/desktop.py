from __future__ import annotations

import socket
import sys
import threading
import shutil
from pathlib import Path

import uvicorn
from PySide6.QtCore import QTimer, Qt
from PySide6.QtWidgets import (
    QApplication,
    QFileDialog,
    QHBoxLayout,
    QLabel,
    QListWidget,
    QMainWindow,
    QMessageBox,
    QPushButton,
    QVBoxLayout,
    QWidget,
)
from PySide6.QtGui import QPixmap

from .config import AppConfig
from .discovery import ServiceAdvertiser, local_ip
from .pairing import make_pairing_payload, write_pairing_qr
from .server import create_app


class HexTransferWindow(QMainWindow):
    def __init__(self, config: AppConfig):
        super().__init__()
        self.config = config
        self.config.load_or_create_token()
        self.server: uvicorn.Server | None = None
        self.server_thread: threading.Thread | None = None
        self.advertiser = ServiceAdvertiser(self.config.port)
        self.setWindowTitle("HEX TRANSFER")
        self.resize(720, 520)
        self._build_ui()
        self.refresh_files()
        QTimer.singleShot(700, self.start_server)

    def _build_ui(self) -> None:
        root = QWidget()
        layout = QVBoxLayout(root)
        title = QLabel("HEX TRANSFER")
        title.setStyleSheet("font-size: 26px; font-weight: 700; color: #185ba0;")
        layout.addWidget(title)
        self.status_label = QLabel("الخادم متوقف")
        layout.addWidget(self.status_label)
        self.address_label = QLabel(f"العنوان: http://{local_ip()}:{self.config.port}")
        layout.addWidget(self.address_label)
        self.token_label = QLabel(f"Token: {self.config.token}")
        self.token_label.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
        layout.addWidget(self.token_label)
        self.qr_label = QLabel("QR Pairing")
        self.qr_label.setFixedSize(180, 180)
        self.qr_label.setScaledContents(True)
        layout.addWidget(self.qr_label)
        self.pairing_label = QLabel()
        self.pairing_label.setWordWrap(True)
        layout.addWidget(self.pairing_label)

        buttons = QHBoxLayout()
        self.start_button = QPushButton("تشغيل الخادم")
        self.start_button.clicked.connect(self.start_server)
        self.stop_button = QPushButton("إيقاف الخادم")
        self.stop_button.clicked.connect(self.stop_server)
        self.stop_button.setEnabled(False)
        add_button = QPushButton("إضافة ملفات إلى Shared")
        add_button.clicked.connect(self.add_files)
        refresh_button = QPushButton("تحديث")
        refresh_button.clicked.connect(self.refresh_files)
        for button in (self.start_button, self.stop_button, add_button, refresh_button):
            buttons.addWidget(button)
        layout.addLayout(buttons)

        layout.addWidget(QLabel(f"مجلد المشاركة: {self.config.shared_dir}"))
        self.file_list = QListWidget()
        layout.addWidget(self.file_list)
        layout.addWidget(QLabel(f"مجلد الاستقبال: {self.config.received_dir}"))
        self.setCentralWidget(root)
        self.refresh_pairing()

    def refresh_pairing(self) -> None:
        host = local_ip()
        payload = make_pairing_payload(host, self.config.port, self.config.token)
        qr_path = self.config.root / "pairing-qr.png"
        try:
            write_pairing_qr(payload, qr_path)
            self.qr_label.setPixmap(QPixmap(str(qr_path)))
        except Exception as exc:
            self.qr_label.setText(f"تعذر إنشاء QR\n{exc}")
        self.pairing_label.setText(f"امسح QR أو استخدم: http://{host}:{self.config.port}")

    def start_server(self) -> None:
        if self.server_thread and self.server_thread.is_alive():
            return
        try:
            application = create_app(self.config)
            uvicorn_config = uvicorn.Config(application, host=self.config.host, port=self.config.port, log_level="warning")
            self.server = uvicorn.Server(uvicorn_config)
            self.server_thread = threading.Thread(target=self.server.run, daemon=True)
            self.server_thread.start()
            self.advertiser.start()
            self.status_label.setText("الخادم يعمل تلقائياً")
            self.start_button.setEnabled(False)
            self.stop_button.setEnabled(True)
        except Exception as exc:
            self.status_label.setText("تعذر تشغيل الخادم")
            QMessageBox.critical(self, "HEX TRANSFER", f"تعذر تشغيل المنفذ {self.config.port}:\n{exc}")

    def stop_server(self) -> None:
        if self.server:
            self.server.should_exit = True
        self.advertiser.stop()
        self.status_label.setText("الخادم متوقف")
        self.start_button.setEnabled(True)
        self.stop_button.setEnabled(False)

    def add_files(self) -> None:
        paths, _ = QFileDialog.getOpenFileNames(self, "اختر الملفات التي ستظهر للهاتف")
        for path_string in paths:
            source = Path(path_string)
            target = self.config.shared_dir / source.name
            if target.exists():
                target = self.config.shared_dir / f"{source.stem} (copy){source.suffix}"
            try:
                shutil.copy2(source, target)
            except OSError as exc:
                QMessageBox.warning(self, "تعذر نسخ الملف", str(exc))
        self.refresh_files()

    def refresh_files(self) -> None:
        self.config.ensure_directories()
        self.file_list.clear()
        for path in sorted(self.config.shared_dir.iterdir()):
            if path.is_file():
                self.file_list.addItem(f"{path.name} — {path.stat().st_size:,} bytes")

    def closeEvent(self, event) -> None:  # noqa: N802
        self.stop_server()
        event.accept()


def run_desktop() -> int:
    app = QApplication(sys.argv)
    if getattr(sys, "frozen", False):
        app_root = Path(sys.executable).resolve().parent
    else:
        app_root = Path(__file__).resolve().parents[1]
    config = AppConfig(app_root / "data")
    window = HexTransferWindow(config)
    window.show()
    return app.exec()
