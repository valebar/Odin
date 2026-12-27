@rem Sets ODIN_ARM64 to 1 if the odin.exe given as the argument is an arm64 build, and to 0 otherwise, from the machine
@rem field of its PE header (43620 is IMAGE_FILE_MACHINE_ARM64, 0xAA64). The test scripts skip what doesn't apply to arm64.
@set ODIN_ARM64=0
@for /f %%m in ('powershell -NoProfile -Command "$b = [IO.File]::ReadAllBytes('%~1'); [BitConverter]::ToUInt16($b, [BitConverter]::ToInt32($b, 0x3C) + 4)" 2^>NUL') do @if "%%m" == "43620" set ODIN_ARM64=1
