VERSION_MANIFEST = $$PWD/manifest.json

version_header.input = VERSION_MANIFEST
version_header.output = $$OUT_PWD/omapkg_version.h
version_header.commands = $$PWD/bin/gen-version-header ${QMAKE_FILE_IN} ${QMAKE_FILE_OUT}
version_header.CONFIG = no_link target_predeps
QMAKE_EXTRA_COMPILERS += version_header

INCLUDEPATH += $$OUT_PWD
