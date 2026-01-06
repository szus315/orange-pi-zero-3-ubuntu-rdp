cat << 'EOF' > setup-rdp.sh
#!/usr/bin/env bash
set -e

echo "=== RDP setup for Ubuntu (ARM / Orange Pi) ==="

if [ "$EUID" -ne 0 ]; then
  echo "Run as root: sudo ./setup-rdp.sh"
  exit 1
fi

# -----------------------------
# Packages
# -----------------------------
apt update
apt install -y xrdp dbus-x11 x11-xserver-utils

# -----------------------------
# Detect Desktop Environment
# -----------------------------
DE=""

if command -v startxfce4 >/dev/null; then
  DE="xfce4"
elif command -v startlxqt >/dev/null; then
  DE="lxqt"
elif command -v startlxde >/dev/null; then
  DE="lxde"
elif command -v gnome-session >/dev/null; then
  DE="gnome"
fi

if [ -z "$DE" ]; then
  echo "No supported desktop environment detected."
  echo "Install one (xfce4 recommended)."
  exit 1
fi

echo "Detected desktop: $DE"

# -----------------------------
# Enable xrdp
# -----------------------------
systemctl enable xrdp
adduser xrdp ssl-cert || true

# -----------------------------
# Create global xsession fallback
# -----------------------------
cat > /etc/xrdp/startwm.sh << 'EOWM'
#!/bin/sh
unset DBUS_SESSION_BUS_ADDRESS
unset XDG_RUNTIME_DIR
exec /etc/X11/Xsession
EOWM

chmod +x /etc/xrdp/startwm.sh

# -----------------------------
# Create default .xsession template
# -----------------------------
case "$DE" in
  xfce4) CMD="startxfce4" ;;
  lxqt)  CMD="startlxqt" ;;
  lxde)  CMD="startlxde" ;;
  gnome) CMD="gnome-session --session=ubuntu" ;;
esac

echo "Default session command: $CMD"

cat > /etc/skel/.xsession << EOF2
#!/bin/sh
exec $CMD
EOF2

chmod +x /etc/skel/.xsession

# -----------------------------
# Fix PAM (black screen on ARM)
# -----------------------------
PAM_FILE="/etc/pam.d/xrdp-sesman"
if ! grep -q pam_systemd.so "$PAM_FILE"; then
  sed -i '/@include common-session/i session required pam_systemd.so' "$PAM_FILE"
fi

# -----------------------------
# Restart services
# -----------------------------
systemctl restart xrdp
systemctl restart xrdp-sesman

echo
echo "=== DONE ==="
echo "If user already exists, copy .xsession manually:"
echo "cp /etc/skel/.xsession /home/<user>/ && chown <user>:<user> /home/<user>/.xsession"
echo
echo "Reboot recommended."
EOF
