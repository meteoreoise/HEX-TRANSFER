from __future__ import annotations

import socket

from zeroconf import ServiceInfo, Zeroconf


def local_ip() -> str:
    try:
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        sock.connect(("8.8.8.8", 80))
        address = sock.getsockname()[0]
        sock.close()
        return address
    except OSError:
        return "127.0.0.1"


class ServiceAdvertiser:
    def __init__(self, port: int, name: str = "HEX TRANSFER"):
        self.port = port
        self.name = name
        self.zeroconf: Zeroconf | None = None
        self.info: ServiceInfo | None = None

    def start(self) -> None:
        if self.zeroconf:
            return
        address = socket.inet_aton(local_ip())
        self.info = ServiceInfo(
            "_hextransfer._tcp.local.",
            f"{self.name}._hextransfer._tcp.local.",
            addresses=[address],
            port=self.port,
            properties={b"app": b"HEX TRANSFER", b"version": b"1.0"},
        )
        self.zeroconf = Zeroconf()
        self.zeroconf.register_service(self.info)

    def stop(self) -> None:
        if self.zeroconf and self.info:
            try:
                self.zeroconf.unregister_service(self.info)
            finally:
                self.zeroconf.close()
        self.zeroconf = None
        self.info = None
