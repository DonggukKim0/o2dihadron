PROGRAM         = JCorrAnalysisRun3

LIBDIRARCH      = lib

# Detect operating system
UNAME_S := $(shell uname -s)

# Set compiler and flags based on platform
ifeq ($(UNAME_S),Darwin)
    # macOS settings
    CXX             = clang++
    CXXFLAGS        = -O2 -g -arch arm64 \
               -isysroot /Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk \
               -mmacosx-version-min=14.0 \
               -Wno-unknown-warning-option \
               -fPIC \
               -stdlib=libc++
    LD              = clang++
else
    # Linux settings
    CXX             = g++
    CXXFLAGS        = -O2 -g -fPIC
    LD              = g++
endif

SOFLAGS         = -shared -Wno-deprecated
# Use C++20 for O2 Framework compatibility (override ROOT's C++17)
CXXFLAGS        += $(shell root-config --cflags | sed 's/-std=c++[0-9]*/-std=c++20/')
LIBS            = $(shell root-config --libs)

#INCS += $(shell $(FASTJET)/bin/fastjet-config --cxxflags )
#LIBS += $(shell $(FASTJET)/bin/fastjet-config --libs --plugins ) $(INCS)

# LIBS	       += -L$(PYTHIA8)/$(LIBDIRARCH) -lpythia8 -llhapdfdummy
# LIBS	       += -L$(PYTHIA8)/lib -lpythia8
# INCS           += -I$(PYTHIA8)/include

# Check if environment is set up (setup_o2.sh should be sourced)
ifndef ALIBUILD_WORK_DIR
    $(warning ALIBUILD_WORK_DIR is not set. Please run: source setup_o2.sh)
    $(warning Using hardcoded paths as fallback)

    # Platform-specific O2 Framework paths (fallback)
    ifeq ($(UNAME_S),Darwin)
        # macOS O2 paths
        O2_ROOT = /Users/djkim/alice/sw/osx_arm64/O2/dev-local1
        O2PHYSICS_ROOT = /Users/djkim/alice/sw/osx_arm64/O2Physics/master-local1
        FAIRLOGGER_ROOT = /Users/djkim/alice/sw/osx_arm64/FairLogger/latest
        FMT_ROOT = /Users/djkim/alice/sw/osx_arm64/fmt/latest
    else
        # Linux O2 paths
        O2_ROOT = /home/alice/sw/ubuntu2204_x86-64/O2/latest
        O2PHYSICS_ROOT = /home/alice/sw/ubuntu2204_x86-64/O2Physics/latest
        FAIRLOGGER_ROOT = /home/alice/sw/ubuntu2204_x86-64/FairLogger/latest
        FMT_ROOT = /home/alice/sw/ubuntu2204_x86-64/fmt/latest
    endif
else
    # Use environment variables from setup_o2.sh
    ifeq ($(UNAME_S),Darwin)
        # Default to osx_arm64 if ALIBUILD_ARCH not set
        ALIBUILD_ARCH ?= osx_arm64
        # Prefer aliBuild "latest-master-o2" (symlinked) to match the sourced alienv env
        O2_ROOT ?= $(ALIBUILD_WORK_DIR)/$(ALIBUILD_ARCH)/O2/latest-master-o2
        O2PHYSICS_ROOT ?= $(ALIBUILD_WORK_DIR)/$(ALIBUILD_ARCH)/O2Physics/latest-master-o2
        FAIRLOGGER_ROOT ?= $(ALIBUILD_WORK_DIR)/$(ALIBUILD_ARCH)/FairLogger/latest
        FMT_ROOT ?= $(ALIBUILD_WORK_DIR)/$(ALIBUILD_ARCH)/fmt/latest
    else
        # Linux - detect architecture and use environment
        ALIBUILD_ARCH ?= ubuntu2204_x86-64
        O2_ROOT = $(ALIBUILD_WORK_DIR)/$(ALIBUILD_ARCH)/O2/latest
        O2PHYSICS_ROOT = $(ALIBUILD_WORK_DIR)/$(ALIBUILD_ARCH)/O2Physics/latest
        FAIRLOGGER_ROOT = $(ALIBUILD_WORK_DIR)/$(ALIBUILD_ARCH)/FairLogger/latest
        FMT_ROOT = $(ALIBUILD_WORK_DIR)/$(ALIBUILD_ARCH)/fmt/latest
    endif
endif

INCS += -I$(O2_ROOT)/include \
        -I$(O2_ROOT)/include/Framework \
        -I$(O2PHYSICS_ROOT)/include \
        -I$(FAIRLOGGER_ROOT)/include \
        -I$(FMT_ROOT)/include

LIBS += -L$(O2_ROOT)/lib \
        -L$(O2PHYSICS_ROOT)/lib \
        -L$(FAIRLOGGER_ROOT)/lib \
        -L$(FMT_ROOT)/lib \
        -L$(ROOTSYS)/lib \
        -Wl,-rpath,$(O2_ROOT)/lib \
        -Wl,-rpath,$(O2PHYSICS_ROOT)/lib \
        -Wl,-rpath,$(FAIRLOGGER_ROOT)/lib \
        -Wl,-rpath,$(FMT_ROOT)/lib \
        -lO2Framework \
        -lO2PhysicsPWGCFCore \
        -lO2PhysicsAnalysisCore \
        -lFairLogger \
        -lfmt

CXXFLAGS       += $(INCS)

HDRSDICT = src/AliJBaseTrack.h src/AliJBaseEventHeader.h
HDRS += $(HDRSDICT) nanoDict.h

SRCS 		= $(HDRS:.h=.cxx)
OBJS		= $(HDRS:.h=.o)

%.o: %.cxx %.h
	#$(COMPILE.C) $(OUTPUT_OPTION) $(INCS) -c $<
	$(COMPILE.C) $(OUTPUT_OPTION) $<


$(PROGRAM):     $(OBJS) $(PROGRAM).C 
				$(CXX) -L$(PWD) $(PROGRAM).C $(CXXFLAGS) $(OBJS) $(LIBS) -o $(PROGRAM)
				@echo "$(PROGRAM) done"

.PHONY : clean debug

clean : 
	@echo cleaning up
	rm -f $(OBJS) core *Dict*  $(PROGRAM).o $(PROGRAM) || echo "already cleaned"

cl:  clean $(PROGRAM)

debug:
	echo $(OBJS)

nanoDict.cc: $(HDRSDICT)
		@echo "Generating dictionary ..."
		@rm -f nanoDict.cc nanoDict.hh nanoDict.h
		@rootcling nanoDict.cc -c -Done $(HDRSDICT)

# Environment check target
.PHONY: env-check
env-check:
	@echo "Build Environment Configuration:"
	@echo "  Platform:        $(UNAME_S)"
	@echo "  Compiler:        $(CXX)"
	@echo "  C++ Standard:    $(filter -std=%,$(CXXFLAGS))"
ifdef ALIBUILD_WORK_DIR
	@echo "  AliBuild Work:   $(ALIBUILD_WORK_DIR)"
	@echo "  Architecture:    $(ALIBUILD_ARCH)"
endif
	@echo "  O2 Root:         $(O2_ROOT)"
	@echo "  O2Physics Root:  $(O2PHYSICS_ROOT)"
	@echo "  ROOT:            $(shell root-config --prefix 2>/dev/null || echo 'NOT FOUND')"
	@echo "  FairLogger:      $(FAIRLOGGER_ROOT)"
	@echo "  fmt:             $(FMT_ROOT)"
	@echo ""
