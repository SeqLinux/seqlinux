# This file belongs only to the installer ISO, never to installed-user defaults.
[[ -r /etc/bash.bashrc ]] && source /etc/bash.bashrc
PS1='[seq-installer \W]$ '
if [[ ${SEQ_INSTALLER_DIAGNOSTICS:-} == 1 ]]; then
    unset SEQ_INSTALLER_DIAGNOSTICS
    /usr/bin/seq-installer-diagnostics
fi
/usr/bin/seq-installer-help
