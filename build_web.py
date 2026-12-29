"""Build a single-thread Godot Web export from this checkout on Linux x64."""
import concurrent.futures, hashlib, io, os, pathlib, shutil, struct, subprocess, tempfile, urllib.request, zipfile, zlib
Path = pathlib.Path
root = Path(__file__).resolve().parent
url = 'https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_'
cache = Path(os.environ.get('GODOT_BUILD_CACHE', '/tmp/ldh-godot-4.8'))
cache.mkdir(exist_ok=True, parents=True)
def download(name, digest, offset=None):
    path = cache/name
    if path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest()==digest:
        return path
    headers = {'User-Agent':'Ludhiana-Web-Build'}
    if offset:
        headers['Range']=f'bytes={offset}-{offset+9688851+512}'
    with urllib.request.urlopen(urllib.request.Request(url+name,headers=headers),timeout=150) as response:
        if offset:
            # Read only the official web_nothreads_release.zip entry in the 4.8 archive.
            if response.status != 206:
                raise RuntimeError('The template download requires HTTP range support')
            record=response.read()
            assert record[:4]==b'PK\x03\x04'
            n,m=struct.unpack_from('<HH',record,26)
            assert record[30:30+n]==b'templates/web_nothreads_release.zip'
            data=record[30+n+m:30+n+m+9688851]
            if record[8]==8:
                data=zlib.decompress(data,-15)
        else:
            data=response.read()
    if hashlib.sha256(data).hexdigest()!=digest:
        raise RuntimeError('Unexpected SHA-256 for '+name)
    path.write_bytes(data)
    return path
with concurrent.futures.ThreadPoolExecutor(2) as pool:
    editor=pool.submit(download,'linux.x86_64.zip','df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893')
    web=pool.submit(download,'export_templates.tpz','db4f4b1b66353f7e33e0f190dc2e608e50970a1995e8ad9628e8d2852e57105a',1123487494)
    template=web.result()
    archive=editor.result()
with tempfile.TemporaryDirectory() as tmp:
    work=Path(tmp)
    with zipfile.ZipFile(archive) as z:
        engine=Path(z.extract('Godot_v4.8-stable_linux.x86_64',work))
    engine.chmod(0o755)
    target=work/'godot/export_templates/4.8.stable'
    target.mkdir(parents=True)
    shutil.copyfile(template,target/'web_nothreads_release.zip')
    project=work/'game'
    project.mkdir()
    for name in ['assets','scripts']:
        shutil.copytree(root/name,project/name)
    for name in ['project.godot','Main.tscn','export_presets.cfg']:
        shutil.copyfile(root/name,project/name)
    out=root/'dist'
    out.mkdir(exist_ok=True)
    for args in [['--import'],['--export-release','Web',str(out/'index.html')]]:
        subprocess.run([engine,'--headless','--single-threaded-scene',*args],cwd=project,env=dict(os.environ,XDG_DATA_HOME=tmp),check=True)
    page=out/'index.html'
    page.write_text(page.read_text().replace('engine.startGame({','window.launchCity = () => engine.startGame({').replace('</body>',(root/'controls.html').read_text()+'\n</body>'))
    assert (out/'index.wasm').stat().st_size>30000000 and (out/'index.pck').stat().st_size>10000
