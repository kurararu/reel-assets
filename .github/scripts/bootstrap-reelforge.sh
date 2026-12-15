#!/usr/bin/env bash
# Run as root on Oracle Linux 9. Cloud-init runs this with the default opc user.
set -euo pipefail
owner=${1:-opc}
test "$(id -u)" -eq 0
id "$owner" >/dev/null
install -d -m 755 /opt/reelforge /opt/reelforge/app /opt/reelforge/bin
exec > >(tee -a /var/log/reelforge-bootstrap.log) 2>&1
trap 'touch /opt/reelforge/bootstrap.failed' ERR
rm -f /opt/reelforge/bootstrap.failed /opt/reelforge/runtime-ready
dnf -y install dnf-plugins-core oracle-epel-release-el9
dnf config-manager --set-enabled ol9_codeready_builder
dnf -y install https://mirrors.rpmfusion.org/free/el9/rpmfusion-free-release-9.noarch.rpm
dnf -y install python3.11 python3.11-pip ffmpeg dejavu-sans-fonts fontconfig libgomp util-linux
chown -R "$owner":"$(id -gn "$owner")" /opt/reelforge
runuser -u "$owner" -- python3.11 -m venv /opt/reelforge/venv
runuser -u "$owner" -- /opt/reelforge/venv/bin/pip install --upgrade 'pip<26'
runuser -u "$owner" -- /opt/reelforge/venv/bin/pip install 'numpy==2.2.6' 'opencv-python-headless==4.11.0.86' 'Pillow==11.2.1' 'faster-whisper==1.1.1' 'ctranslate2==4.6.0' 'av==17.0.0' 'piper-tts==1.3.0' 'kokoro-onnx==0.4.9' 'soundfile==0.13.1'
ffmpeg -version >/dev/null
test -r "$(fc-match -f '%{file}' 'DejaVu Sans')"
/opt/reelforge/venv/bin/python -c 'import cv2, ctranslate2, faster_whisper, av, kokoro_onnx, soundfile; print("ARM media dependencies OK")'
test -x /opt/reelforge/venv/bin/piper
touch /opt/reelforge/runtime-ready
