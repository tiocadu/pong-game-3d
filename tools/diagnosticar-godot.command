#!/bin/zsh
# Executar por duplo clique no Finder: diagnóstico fora do shell restrito do agente.
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
export PONG_PROJECT_DIR="$PROJECT_DIR"
export PONG_GODOT_BIN="$GODOT_BIN"
/usr/bin/python3 - <<'PY'
import os, pathlib, subprocess, datetime
root = pathlib.Path(os.environ['PONG_PROJECT_DIR'])
godot = os.environ['PONG_GODOT_BIN']
log = root / 'godot-diagnostico.txt'
with log.open('w') as f:
    def write(s):
        print(s, flush=True)
        f.write(s + '\n'); f.flush()
    def run(args, timeout=45):
        write('\n$ ' + ' '.join(args))
        try:
            p = subprocess.run(args, cwd=root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=timeout)
            write(p.stdout); write('Código de saída: ' + str(p.returncode))
            return p.returncode == 0 and 'SCRIPT ERROR' not in p.stdout and 'Parse Error' not in p.stdout
        except subprocess.TimeoutExpired as e:
            write('Tempo limite atingido. Processo encerrado.')
            if e.stdout: write(e.stdout.decode(errors='replace') if isinstance(e.stdout, bytes) else e.stdout)
        except OSError as e:
            write(str(e))
        return False
    write('Diagnóstico Godot — ' + datetime.datetime.now().isoformat())
    run(['/usr/bin/sw_vers'])
    run(['/usr/bin/uname', '-m'])
    run(['/usr/bin/codesign', '--verify', '--deep', '--strict', '--verbose=2', '/Applications/Godot.app'])
    if run([godot, '--version']):
        if run([godot, '--headless', '--path', str(root), '--editor', '--quit']):
            if run([godot, '--headless', '--path', str(root), '--script', 'res://tests/smoke.gd']):
                write('Importação e testes concluídos. Abrindo o editor...')
                p = subprocess.run(['/usr/bin/open', '-a', '/Applications/Godot.app', '--args', '--editor', '--path', str(root)], capture_output=True, text=True)
                write(p.stdout + p.stderr)
                write('Código do pedido de abertura: ' + str(p.returncode))
                write('Pressione F5 no editor para jogar.')
    write('\nResultado salvo em ' + str(log))
PY
printf '\nPressione Enter para fechar.\n'
read -r
