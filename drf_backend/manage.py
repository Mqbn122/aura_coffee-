#!/usr/bin/env python
import os
import sys
from pathlib import Path

def main():
    local_env = Path(__file__).resolve().parent / 'venv'
    interpreter = local_env / ('Scripts/python.exe' if os.name == 'nt' else 'bin/python')
    if sys.prefix == sys.base_prefix and interpreter.is_file():
        os.execv(str(interpreter), [str(interpreter), *sys.argv])
    os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')
    from django.core.management import execute_from_command_line
    execute_from_command_line(sys.argv)

if __name__ == '__main__':
    main()
