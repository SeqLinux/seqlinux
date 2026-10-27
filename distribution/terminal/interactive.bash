# Entry point for `seq-terminal`; ordinary personal rc files are preserved.
[[ $- == *i* ]] || return
_seq_terminal_data=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# The existing laptop welcome helper honours this switch. Avoid a duplicate logo.
SEQ_TERMINAL_CLEAN=1
[[ ! -r ~/.bashrc ]] || source ~/.bashrc
unset SEQ_TERMINAL_CLEAN
source "$_seq_terminal_data/bashrc"
_seq_terminal_welcome
unset _seq_terminal_data
