# Builds the platform and the FIR application without the Vitis GUI.
# Started by 1_build.bat:  vitis -s build_vitis.py
import glob
import os
import shutil
import sys
import zipfile

XSA_DEFAULT = r"D:\work\comp1\FIR_HW_CNN\system_wrapper.xsa"
WORK_ROOT = r"D:\work\comp1"

kit = os.path.abspath(os.environ.get("FIR_KIT") or os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(kit, "out")


def stop(text):
    print("\nSTOP: " + text)
    sys.exit(1)


def check_xsa(xsa):
    if not os.path.isfile(xsa):
        stop("XSA file not found: " + xsa +
             "\nIn Vivado: File > Export > Export Hardware > Include bitstream")
    with zipfile.ZipFile(xsa) as z:
        names = z.namelist()
        bits = [n for n in names if n.endswith(".bit")]
        inits = [n for n in names if os.path.basename(n) == "ps7_init.tcl"]
        if not bits:
            stop("The XSA has no bitstream. Export again with 'Include bitstream'.")
        if not inits:
            stop("The XSA has no ps7_init.tcl.")
        os.makedirs(out, exist_ok=True)
        for name, target in ((bits[0], "system.bit"), (inits[0], "ps7_init.tcl")):
            with z.open(name) as src, open(os.path.join(out, target), "wb") as dst:
                shutil.copyfileobj(src, dst)


def new_workspace():
    # A new folder every time: nothing that exists is deleted
    n = 1
    while os.path.exists(os.path.join(WORK_ROOT, "vitis_fir_auto%d" % n)):
        n += 1
    return os.path.join(WORK_ROOT, "vitis_fir_auto%d" % n)


def find_ready(xsa):
    # A workspace whose platform is already built from this XSA
    for ws in sorted(glob.glob(os.path.join(WORK_ROOT, "vitis_fir_auto*")),
                     key=os.path.getmtime, reverse=True):
        xpfm = os.path.join(ws, "fir_platform", "export", "fir_platform", "fir_platform.xpfm")
        src = os.path.join(ws, "fir_app", "src", "helloworld.c")
        if os.path.isfile(xpfm) and os.path.isfile(src) \
                and os.path.getmtime(xpfm) > os.path.getmtime(xsa):
            return ws, src
    return None


def finish(client, workspace, elf_out):
    build = os.path.join(workspace, "fir_app", "build")
    for old in glob.glob(os.path.join(build, "**", "*.elf"), recursive=True):
        os.remove(old)          # only the output of an earlier build
    client.get_component(name="fir_app").build()
    elfs = glob.glob(os.path.join(build, "**", "*.elf"), recursive=True)
    if not elfs:
        stop("Application build failed. Send the messages above.")
    shutil.copyfile(max(elfs, key=os.path.getmtime), elf_out)
    print("\nBUILD OK: " + elf_out)


def main():
    xsa = os.environ.get("FIR_XSA", XSA_DEFAULT)
    elf_out = os.path.join(out, "fir_app.elf")
    if os.path.exists(elf_out):
        os.remove(elf_out)
    check_xsa(xsa)

    import vitis
    ready = find_ready(xsa)
    if ready:
        workspace, src = ready
        print("Platform is ready, building only the application: " + workspace)
        client = vitis.create_client()
        client.set_workspace(workspace)
        shutil.copyfile(os.path.join(kit, "main.c"), src)
        finish(client, workspace, elf_out)
        vitis.dispose()
        return

    workspace = new_workspace()
    print("Workspace: " + workspace)
    os.makedirs(workspace)
    client = vitis.create_client()
    client.set_workspace(workspace)

    print("1/3 platform (takes a few minutes)")
    platform = client.create_platform_component(
        name="fir_platform", hw_design=xsa, os="standalone", cpu="ps7_cortexa9_0")
    domains = [d["domain_name"] for d in platform.list_domains()]
    domain = next((d for d in domains if "fsbl" not in d.lower()), domains[0])
    client.get_component(name="fir_platform").build()

    xpfm = os.path.join(workspace, "fir_platform", "export", "fir_platform", "fir_platform.xpfm")
    if not os.path.isfile(xpfm):
        stop("Platform build failed. Send the messages above.")

    print("2/3 application")
    client.create_app_component(
        name="fir_app", platform=xpfm, domain=domain, template="hello_world")
    found = glob.glob(os.path.join(workspace, "fir_app", "src", "**", "helloworld.c"), recursive=True)
    if not found:
        stop("helloworld.c not found in the application.")
    shutil.copyfile(os.path.join(kit, "main.c"), found[0])

    print("3/3 build")
    finish(client, workspace, elf_out)
    vitis.dispose()


main()
