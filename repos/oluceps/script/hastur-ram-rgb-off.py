"""Turn off Hastur's ENE DDR5 RGB through the Gigabyte firmware SMBus methods."""

from pathlib import Path


ACPI_CALL = Path("/proc/acpi/call")
BOARD_NAME = "B850M AORUS ELITE WIFI6E ICE"
RAM_BUS = 2  # GSA1's primary AMD FCH SMBus at 0x0b00
ENE_VERSION = b"AUDA0-E6K5-0101\x00"
ENE_VERSION_REGISTER = 0x1000
ENE_DIRECT_REGISTER = 0x8020
ENE_MODE_REGISTER = 0x8021
ENE_APPLY_REGISTER = 0x80A0


def smbus(method, address, command, *data):
    # GSA1 uses wire addresses with the R/W bit clear for the address argument.
    arguments = " ".join(hex(value) for value in (RAM_BUS, address << 1, command, *data))
    ACPI_CALL.write_text(f"\\GSA1.{method} {arguments}\n", encoding="ascii")
    reply = ACPI_CALL.read_bytes().rstrip(b"\x00\n")
    if not reply.startswith(b"0x"):
        raise RuntimeError(f"{method} at {address:#04x} returned {reply!r}")
    return int(reply, 16)


def select_register(address, register):
    # ENE expects the high register byte first in the SMBus word transaction.
    word = ((register & 0xFF) << 8) | (register >> 8)
    if smbus("SMM4", address, 0x00, word) != 1:
        raise RuntimeError(f"Could not select ENE register {register:#06x} at {address:#04x}")


def read_register(address, register):
    select_register(address, register)
    return smbus("SMM3", address, 0x81)


def write_register(address, register, value):
    select_register(address, register)
    if smbus("SMM2", address, 0x01, value) != 1:
        raise RuntimeError(f"Could not write ENE register {register:#06x} at {address:#04x}")


def main():
    board = Path("/sys/class/dmi/id/board_name").read_text().strip()
    if board != BOARD_NAME:
        raise SystemExit(f"Unsupported board for Gigabyte ACPI RAM RGB control: {board}")

    found = False
    for address in range(0x70, 0x78):
        # Check the ENE signature with reads before selecting or writing registers.
        if not all(smbus("SMM3", address, 0xA0 + index) == index for index in range(16)):
            continue
        version = bytes(
            read_register(address, ENE_VERSION_REGISTER + index)
            for index in range(len(ENE_VERSION))
        )
        if version != ENE_VERSION:
            print(f"Skipping ENE controller at {address:#04x} with firmware {version!r}")
            continue

        write_register(address, ENE_MODE_REGISTER, 0)
        write_register(address, ENE_DIRECT_REGISTER, 0)
        write_register(address, ENE_APPLY_REGISTER, 1)
        mode = read_register(address, ENE_MODE_REGISTER)
        direct = read_register(address, ENE_DIRECT_REGISTER)
        if mode != 0 or direct != 0:
            raise RuntimeError(f"ENE RGB state at {address:#04x} is mode={mode}, direct={direct}")
        print(f"ENE DDR5 RGB off at {address:#04x} (mode and direct mode verified)")
        found = True

    if not found:
        raise SystemExit("Hastur's AUDA0-E6K5-0101 RAM RGB controller was not detected")


if __name__ == "__main__":
    main()
