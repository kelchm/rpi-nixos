{ writeShellScriptBin, python3 }:
writeShellScriptBin "uconsole-aio" ''
  exec ${python3.interpreter} -I ${./aio.py} "$@"
''
