from pathlib import Path
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from functools import partial
from threading import Thread
from playwright.sync_api import sync_playwright
from PIL import Image
import time
root=Path("dist").resolve()
out=Path("screenshots")
out.mkdir(exist_ok=True)
server=ThreadingHTTPServer(("127.0.0.1",8765),partial(SimpleHTTPRequestHandler,directory=str(root)))
Thread(target=server.serve_forever,daemon=True).start()
try:
    with sync_playwright() as p:
        browser=p.chromium.launch(headless=True,args=["--no-sandbox","--use-angle=swiftshader","--enable-unsafe-swiftshader","--disable-dev-shm-usage"])
        page=browser.new_page(viewport={"width":1280,"height":720},device_scale_factor=1)
        messages=[]
        errors=[]
        page.on("console",lambda m: messages.append(m.text))
        page.on("pageerror",lambda e: errors.append(str(e)))
        page.goto("http://127.0.0.1:8765/index.html",wait_until="domcontentloaded",timeout=120000)
        deadline=time.monotonic()+180
        while not any("FIRST_CONTACT_READY" in m for m in messages) and time.monotonic()<deadline:
            page.wait_for_timeout(1000)
        page.wait_for_timeout(2200)
        page.screenshot(path=str(out/"01-overview.png"),timeout=60000)
        assert any("FIRST_CONTACT_READY" in m for m in messages), "Godot scene never reported ready"
        assert not errors, errors
        page.locator("canvas").focus()
        page.keyboard.press("f")
        page.wait_for_timeout(2500)
        page.screenshot(path=str(out/"02-human-colony.png"),timeout=60000)
        page.keyboard.press("Tab")
        page.wait_for_timeout(2500)
        page.screenshot(path=str(out/"03-human-infantry.png"),timeout=60000)
        page.keyboard.press("v")
        page.wait_for_timeout(2500)
        page.screenshot(path=str(out/"04-vanguard-inspection.png"),timeout=60000)
        assert any("VANGUARD_INSPECTION" in m for m in messages),"Vanguard inspection did not open"
        page.keyboard.down("e")
        page.wait_for_timeout(1000)
        page.keyboard.up("e")
        page.wait_for_timeout(1000)
        page.screenshot(path=str(out/"05-vanguard-rotated.png"),timeout=60000)
        assert any("VANGUARD_TEXTURED_MODEL_LOADED" in m or "VANGUARD_PLACEHOLDER_ACTIVE" in m for m in messages),"Missing asset provenance"
        if Path("first_contact/models/vanguard_mk1.glb").exists():
            assert any("VANGUARD_TEXTURED_MODEL_LOADED" in m for m in messages),"Actual asset missing in export"
        for f in out.glob("*.png"):
            im=Image.open(f).convert("RGB").resize((128,72))
            assert len(im.getcolors(10000) or [])>100, f"Blank/low diversity frame {f}"
        print("BROWSER_SCREENSHOTS_OK")
        browser.close()
finally:
    server.shutdown()
    if "messages" in globals():
        Path("browser.log").write_text("\n".join(messages+errors))
