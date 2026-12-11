export ARCHS = arm64 arm64e
export TARGET = iphone:clang:latest:15.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = fix120hz90

fix120hz90_FILES = Tweak.xm BXAppListHook.xm
fix120hz90_CFLAGS = -fobjc-arc -Wall -Wno-unused-parameter -Wno-unused-variable -Wno-deprecated-declarations
fix120hz90_FRAMEWORKS = UIKit Foundation
# WebKit is intentionally NOT linked (resolved at runtime via objc_getClass)
# so the dylib has no hard WebKit dependency that could block loading inside
# restricted system apps such as Files.
# BXAppListHook uses PSSpecifier from Preferences.framework; resolve it at
# runtime (CI SDK has no Preferences tbd).
fix120hz90_LDFLAGS += -undefined dynamic_lookup

include $(THEOS_MAKE_PATH)/tweak.mk
