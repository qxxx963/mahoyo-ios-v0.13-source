#!/usr/bin/env python3
"""Interactive local preparation launcher. No game download or Steam login."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import urllib.request
import venv

ROOT = Path(__file__).resolve().parents[2]
JAR_NAME = 'iced-x86-1.21.0.jar'
JAR_URL = 'https://repo.maven.apache.org/maven2/io/github/icedland/iced/iced-x86/1.21.0/' + JAR_NAME


def entered_path(prompt, default=None):
    answer = input(prompt).strip().strip('"')
    if not answer and default is not None:
        return default
    if not answer:
        raise ValueError('没有输入路径。')
    return Path(answer).expanduser().resolve()


def yes(prompt):
    return input(prompt + ' [y/N] ').strip().lower() in ('y', 'yes')


def check_java():
    java_home = os.environ.get('JAVA_HOME')
    if java_home:
        os.environ['PATH'] = str(Path(java_home) / 'bin') + os.pathsep + os.environ.get('PATH', '')
    if not shutil.which('javac') or not shutil.which('java'):
        raise RuntimeError('请先安装 JDK 21（不是仅 JRE），并设置 JAVA_HOME 或 PATH。')
    version = subprocess.check_output(['javac', '-version'], stderr=subprocess.STDOUT, text=True)
    m = re.search(r'javac\s+(\d+)', version)
    if not m or int(m.group(1)) < 21:
        raise RuntimeError('需要 JDK 21 或更新版：' + version.strip())


def dependencies():
    cache = ROOT / '.ios-prepare-tools'
    cache.mkdir(exist_ok=True)
    envdir = cache / 'venv'
    python = envdir / ('Scripts/python.exe' if os.name == 'nt' else 'bin/python')
    if not python.is_file():
        venv.EnvBuilder(with_pip=True).create(envdir)
    probe = subprocess.run([str(python), '-c', 'import PIL,numpy'], capture_output=True)
    if probe.returncode:
        if not yes('需要为本工具安装 Pillow 和 NumPy（仅工具依赖，联网下载，不下载游戏）。继续？'):
            raise RuntimeError('未安装 Python 工具依赖。')
        subprocess.run([str(python), '-m', 'pip', 'install', '-r', str(ROOT / 'requirements.txt')], check=True)
    jar = cache / JAR_NAME
    if not jar.is_file():
        print('需要原项目的 iced-x86 Java 库 1.21.0。')
        path = input('已有 JAR 时输入路径；没有则直接回车：').strip().strip('"')
        if path:
            jar = Path(path).expanduser().resolve()
            if not jar.is_file():
                raise ValueError('JAR 文件不存在。')
        elif yes('从 Maven Central 下载该工具库？'):
            temp = cache / (JAR_NAME + '.tmp')
            try:
                with urllib.request.urlopen(JAR_URL, timeout=60) as response, temp.open('wb') as f:
                    shutil.copyfileobj(response, f)
                temp.replace(jar)
            finally:
                temp.unlink(missing_ok=True)
        else:
            raise RuntimeError('缺少 iced-x86 JAR。')
    return python, jar


def main():
    if sys.version_info < (3, 12):
        raise RuntimeError('需要 Python 3.12 或更新版。')
    print('=== Mahoyo iOS v0.14 本地资源准备 ===')
    print('无需 Steam 登录；不执行 WoH.exe，不下载游戏，不转码音频。')
    source = entered_path('请输入 Steam 原始游戏文件夹路径（含 WoH.exe 和 52 个 HFA）：\n> ')
    if not source.is_dir() or not (source / 'WoH.exe').is_file():
        raise ValueError('找不到 WoH.exe；请选择电脑上完整的 Steam 游戏目录。')
    print('1. 仅生成 MahoyoMetadata（推荐：HFA 已在 iPhone 上，需 v0.14）')
    print('2. 生成完整 MahoyoPrepared（兼容 v0.13 和 v0.14，复制全部 HFA 和 MP4）')
    mode = input('选择 1 或 2 [1]：').strip() or '1'
    if mode not in ('1', '2'):
        raise ValueError('无效选项。')
    name = 'MahoyoMetadata' if mode == '1' else 'MahoyoPrepared'
    default = Path.home() / name
    output = entered_path(f'输出文件夹（必须尚不存在）[{default}]：\n> ', default)
    if output.exists() or output.is_relative_to(source) or source.is_relative_to(output):
        raise ValueError('输出必须是新文件夹，且不得位于原游戏目录内部或外层。')
    if mode == '1' and output.name != 'MahoyoMetadata':
        print('传到手机后，请将输出文件夹重命名为 MahoyoMetadata。')
    check_java()
    python, jar = dependencies()
    cmd = [str(python), '-X', 'utf8', str(ROOT/'ios/desktop/prepare.py'), str(source), str(output), '--iced-jar', str(jar)]
    if mode == '1':
        cmd.append('--metadata-only')
    log = ROOT / 'ios-prepare.log'
    print('准备日志：', log)
    with log.open('w', encoding='utf-8') as f, subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace', env={**os.environ,'PYTHONUTF8':'1'}) as process:
        for line in process.stdout:
            print(line, end='', flush=True)
            f.write(line); f.flush()
        if process.wait():
            raise RuntimeError('资源准备失败。请发回 ios-prepare.log。')
    print('准备完成：', output)
    if mode == '1':
        print('将整个 MahoyoMetadata 放进 iPhone 原有 HFA 文件夹。应用内选择 HFA 的父目录。')
    else:
        print('将整个 MahoyoPrepared 文件夹传到 iPhone，应用内选择该文件夹。')


if __name__ == '__main__':
    try:
        main()
    except (Exception, KeyboardInterrupt) as exc:
        print('\n错误：', exc, file=sys.stderr)
        sys.exit(1)
