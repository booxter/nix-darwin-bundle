import sys

import lief


executable = sys.argv[1]
image = lief.parse(executable)
if image.add_library("@executable_path/../libexec/libredirect.dylib") is None:
    sys.exit(f"Could not link the store interposer into {executable}")
image.write(executable)
