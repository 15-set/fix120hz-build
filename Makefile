TARGET := iphone:clang:latest:15.0
ARCHS := arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = fix120hz90
fix120hz90_FILES = Tweak.xm
fix120hz90_FRAMEWORKS = UIKit Foundation QuartzCore
fix120hz90_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/tweak.mk
