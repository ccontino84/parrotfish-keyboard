# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later

Name:       parrotfish-keyboard
Version:    1.6.2
Release:    1
Summary:    Better suggestions and autocorrect for the Sailfish OS keyboard
URL:        https://github.com/ccontino84/parrotfish-keyboard
Source0:    %{name}-%{version}.tar.bz2
# Test versions (with a ~ suffix, as 1.1.0~alpha1) also install the
# developer tools: pf-query and the benchmarks.
%global devtools %(echo '%{version}' | grep -q '~' && echo ON || echo OFF)
# The dictionaries' format (FormatVersion in engine/include/parrotfish/
# dictformat.h; ctest `spec` checks it): a language package works with any
# keyboard of the same format, so a keyboard update needs no new
# dictionaries unless the format changed.
%global dictformat 5
# Voice input: aarch64 only, with prebuilt libraries that
# voice/fetch-deps.sh downloads before the build; Chum's build service works
# offline, so its builds leave voice out.
%global voice 0
%ifarch aarch64
%if 0%{!?_chum:1}
%global voice 1
%endif
%endif
%if %{voice}
%global voicelicense AND LGPL-3.0-or-later AND MIT
%endif
# Chinese input: aarch64 only, libime and fcitx5-utils built from the
# sources cjk/fetch-deps.sh downloads before the build; left out of Chum's
# builds, as voice.
%global cjk 0
%ifarch aarch64
%if 0%{!?_chum:1}
%global cjk 1
%endif
%endif
%if %{cjk}
# libime's Boost headers, kenlm's MIT parts (THIRD-PARTY.md).
%global cjklicense AND BSL-1.0%{!?voicelicense: AND MIT}
%endif
# The emulator (i486, never released; not Chum's i486 builds): the layout
# with a stand-in helper that speaks the protocol (cjk/helper/fakesession.cpp),
# and voice input's stand-in (voice/helper/standin.cpp).
%global cjkui %{cjk}
%global voiceui %{voice}
%ifarch %{ix86}
%if 0%{!?_chum:1}
%global cjkui 1
%global voiceui 1
%endif
%endif
# After voicelicense: tags are read where they stand.
License:    LGPL-2.1-or-later AND BSD-3-Clause AND BSD-2-Clause AND Apache-2.0 AND CC0-1.0 AND LicenseRef-CC-BY-2.0-FR%{?voicelicense: %{voicelicense}}%{?cjklicense: %{cjklicense}}
# The private libraries of voice (sherpa-onnx, onnxruntime) and Chinese
# input (libime, fcitx5-utils) are neither provided to nor required from
# other packages.
%global __provides_exclude_from ^%{_libdir}/%{name}-(voice|cjk)/.*$
%global __requires_exclude ^(libsherpa-onnx-c-api|libonnxruntime|libFcitx5Utils|libIMECore|libIMEPinyin)\\.so.*$
BuildRequires:  cmake
BuildRequires:  python3-base
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(cairo)
BuildRequires:  pkgconfig(freetype2)
BuildRequires:  pkgconfig(harfbuzz)
BuildRequires:  pkgconfig(fontconfig)
BuildRequires:  pkgconfig(sqlite3)
BuildRequires:  pkgconfig(dconf)
# Voice input (voice/)
BuildRequires:  pkgconfig(libpulse-simple)
# The downloads from the settings (downloader/)
BuildRequires:  pkgconfig(Qt5Network)
BuildRequires:  pkgconfig(zlib)
# lrelease, for the settings' translations
BuildRequires:  qt5-qttools-linguist
%if %{cjk}
# Chinese input (cjk/build-deps.sh): Boost's headers (its static
# iostreams, which names bzip2 and zlib, only for libime's CMake check),
# zstd, and msgmerge for fcitx5's CMake.
BuildRequires:  extra-cmake-modules
BuildRequires:  boost-devel
BuildRequires:  boost-static
BuildRequires:  bzip2-devel
BuildRequires:  libzstd-devel
BuildRequires:  gettext
%endif
Requires:   jolla-keyboard
Requires:   qt5-qtdeclarative
# No Requires on a language package: each would wait for the other when
# installed one file at a time (from the Files app). Without one, the
# keyboard types without suggestions, and the settings say so.
Provides:   parrotfish-dictionary-format = %{dictformat}
%if %{voice}
# Voice was a package of its own until 1.3: an update replaces it.
Obsoletes:  %{name}-voice < %{version}-%{release}
Provides:   %{name}-voice = %{version}-%{release}
%endif

# Each %description ends with the metadata for SailfishOS:Chum's app
# (https://github.com/sailfishos-chum/main/blob/main/Metadata.md): it must
# stay the description's last paragraph, with no empty or comment lines in
# it. Other builds leave it out (_chum is defined only on Chum's build
# service).
%description
Word suggestions, autocorrect with undo, learning and next-word prediction
for the Sailfish OS keyboard, in several languages at once: the typing
language follows the text, and emoji. Adds layouts (QWERTY, QWERTZ,
AZERTY, Cyrillic with ЙЦУКЕН, ЯВЕРТЪ and ЉЊЕРТЗ, Greek, and 拼音 for
Chinese on aarch64) to the stock keyboard, with a prediction handler and
a settings section in Text input; no system files are modified, and Jolla's
own layouts are left as they are.

The languages are downloaded from the settings, or installed from the
language packages by script:
parrotfish-keyboard-languages-latin,
parrotfish-keyboard-languages-latin-experimental,
parrotfish-keyboard-languages-cyrillic,
parrotfish-keyboard-languages-greek and, on aarch64,
parrotfish-keyboard-languages-chinese. Each one installs the keyboard too.

%if 0%{?_chum}
Title: Parrotfish Keyboard
Type: inputmethod
DeveloperName: ccontino84
Categories:
 - Utility
Custom:
  Repo: https://github.com/ccontino84/parrotfish-keyboard
Links:
  Homepage: https://github.com/ccontino84/parrotfish-keyboard
  Bugtracker: https://github.com/ccontino84/parrotfish-keyboard/issues
%endif

%package languages-latin
Summary:    Languages for Parrotfish Keyboard: Czech, Dutch, English, Finnish, French, German, Italian, Norwegian, Polish, Portuguese, Romanian, Slovenian, Spanish, Swedish
# The Slovenian dictionary comes from the Sloleks lexicon and the Kres
# n-grams (CC BY-SA 4.0); the Polish one uses SGJP forms (BSD-2-Clause) and
# NKJP n-grams (CC BY 4.0); the Finnish, Swedish and Norwegian ones Leipzig
# news corpora and ParlaMint, the Romanian one Leipzig's (CC BY 4.0).
License:    Apache-2.0 AND CC0-1.0 AND LicenseRef-CC-BY-2.0-FR AND CC-BY-SA-4.0 AND BSD-2-Clause AND CC-BY-4.0
BuildArch:  noarch
Requires:   %{name}
Requires:   parrotfish-dictionary-format = %{dictformat}
Provides:   parrotfish-dictionaries
# Its name until 1.2.
Obsoletes:  parrotfish-languages-latin < %{version}-%{release}
Provides:   parrotfish-languages-latin = %{version}-%{release}
# Both had fi.pfd (the experimental package's up to 1.5.1) and sv, nb and
# ro.pfd (up to 1.5.3).
Conflicts:  %{name}-languages-latin-experimental <= 1.5.3

%description languages-latin
Dictionaries and word-pair data for Parrotfish Keyboard, for languages
written in the Latin script: Czech, Dutch, English, Finnish, French,
German, Italian, Norwegian Bokmål, Polish, Portuguese (Brazil and
Portugal), Romanian, Slovenian, Spanish and Swedish.
Installs Parrotfish Keyboard too.

%if 0%{?_chum}
Title: Parrotfish Latin
Type: addon
DeveloperName: ccontino84
Categories:
 - Utility
Custom:
  Repo: https://github.com/ccontino84/parrotfish-keyboard
Links:
  Homepage: https://github.com/ccontino84/parrotfish-keyboard
  Bugtracker: https://github.com/ccontino84/parrotfish-keyboard/issues
%endif

%package languages-latin-experimental
Summary:    Experimental languages for Parrotfish Keyboard: Catalan, Croatian, Danish, Serbian (Latin), Vietnamese
# The Catalan and Croatian dictionaries use Leipzig corpora and ParlaMint-ES-CT
# and -HR, the Vietnamese one Leipzig's (all CC BY 4.0), the Serbian one the
# srLex lexicon and the srWaC corpus (CC BY-SA 4.0) and ParlaMint-RS (CC BY 4.0).
License:    Apache-2.0 AND CC0-1.0 AND LicenseRef-CC-BY-2.0-FR AND CC-BY-SA-4.0 AND CC-BY-4.0
BuildArch:  noarch
Requires:   %{name}
Requires:   parrotfish-dictionary-format = %{dictformat}
Provides:   parrotfish-dictionaries
# Its name until 1.2.
Obsoletes:  parrotfish-languages-latin-experimental < %{version}-%{release}
Provides:   parrotfish-languages-latin-experimental = %{version}-%{release}

%description languages-latin-experimental
Dictionaries for the Latin-script languages Parrotfish Keyboard supports
less well, for lack of public text or of native speakers to test them:
Catalan, Croatian, Danish, Serbian in Latin letters and Vietnamese.
Installs Parrotfish Keyboard too.

%if 0%{?_chum}
Title: Parrotfish Latin (exp.)
Type: addon
DeveloperName: ccontino84
Categories:
 - Utility
Custom:
  Repo: https://github.com/ccontino84/parrotfish-keyboard
Links:
  Homepage: https://github.com/ccontino84/parrotfish-keyboard
  Bugtracker: https://github.com/ccontino84/parrotfish-keyboard/issues
%endif

%package languages-cyrillic
Summary:    Cyrillic languages for Parrotfish Keyboard: Bulgarian, Russian, Serbian, Ukrainian
# The Ukrainian and Bulgarian wordlists come from Leipzig Corpora Collection
# counts, the Bulgarian forms and pairs also from ParlaMint-BG (CC BY 4.0), the
# Serbian dictionary from the srLex lexicon and the srWaC corpus (CC BY-SA 4.0)
# and ParlaMint-RS (CC BY 4.0).
License:    Apache-2.0 AND CC0-1.0 AND LicenseRef-CC-BY-2.0-FR AND CC-BY-SA-4.0 AND CC-BY-4.0
BuildArch:  noarch
Requires:   %{name}
Requires:   parrotfish-dictionary-format = %{dictformat}
Provides:   parrotfish-dictionaries

%description languages-cyrillic
Dictionaries and word-pair data for Parrotfish Keyboard, for languages
written in the Cyrillic script: Russian, and Bulgarian, Serbian and
Ukrainian (experimental). They are typed on the Auto (Кириллица) layout:
ЙЦУКЕН for Russian and Ukrainian, ЯВЕРТЪ for Bulgarian, ЉЊЕРТЗ for
Serbian. Installs Parrotfish Keyboard too.

%if 0%{?_chum}
Title: Parrotfish Cyrillic
Type: addon
DeveloperName: ccontino84
Categories:
 - Utility
Custom:
  Repo: https://github.com/ccontino84/parrotfish-keyboard
Links:
  Homepage: https://github.com/ccontino84/parrotfish-keyboard
  Bugtracker: https://github.com/ccontino84/parrotfish-keyboard/issues
%endif

%package languages-greek
Summary:    Greek for Parrotfish Keyboard
# It uses Leipzig news corpora and ParlaMint-GR (CC BY 4.0).
License:    Apache-2.0 AND CC0-1.0 AND LicenseRef-CC-BY-2.0-FR AND CC-BY-4.0
BuildArch:  noarch
Requires:   %{name}
Requires:   parrotfish-dictionary-format = %{dictformat}
Provides:   parrotfish-dictionaries

%description languages-greek
The Greek dictionary and word-pair data for Parrotfish Keyboard
(experimental), typed on the Auto (Ελληνικά) layout. Installs Parrotfish
Keyboard too.

%if 0%{?_chum}
Title: Parrotfish Greek
Type: addon
DeveloperName: ccontino84
Categories:
 - Utility
Custom:
  Repo: https://github.com/ccontino84/parrotfish-keyboard
Links:
  Homepage: https://github.com/ccontino84/parrotfish-keyboard
  Bugtracker: https://github.com/ccontino84/parrotfish-keyboard/issues
%endif

%if %{cjk}
%package languages-chinese
Summary:    Chinese pinyin data for Parrotfish Keyboard
# libime's dictionary and language model (libime REUSE.toml).
License:    LGPL-2.1-or-later
BuildArch:  noarch
Requires:   %{name}

%description languages-chinese
The pinyin dictionaries and language model for Parrotfish Keyboard's
Chinese input, typed on the Auto (拼音) layout: the same data the settings
download, without the download. Installs Parrotfish Keyboard too.
%endif

%prep
%autosetup -n %{name}-%{version}

%build
%if %{cjk}
JOBS=%{?_smp_build_ncpus}%{!?_smp_build_ncpus:4} BOOST_STATIC=ON cjk/build-deps.sh build-cjk
%endif
cmake -S . -B build-rpm \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=%{_prefix} \
    -DCMAKE_INSTALL_LIBDIR=%{_lib} \
    -DPARROTFISH_QML_DIR=%{_libdir}/qt5/qml \
    -DPARROTFISH_DEVTOOLS=%{devtools} \
    -DPARROTFISH_VOICE=%{voice} \
    -DPARROTFISH_VOICE_UI=%{voiceui} \
    -DPARROTFISH_CJK=%{cjk} \
    -DPARROTFISH_CJK_UI=%{cjkui} \
    -DPARROTFISH_CJK_PACKAGE_DATA=%{cjk} \
    -DPARROTFISH_CJK_PREFIX=$PWD/build-cjk/prefix \
    -DPARROTFISH_VERSION=%{version}
cmake --build build-rpm -- %{?_smp_mflags}

%install
DESTDIR=%{buildroot} cmake --install build-rpm
# The dictionaries go to the language packages.
python3 -I tools/split-languages.py %{buildroot}%{_datadir}/%{name} %{_datadir}/%{name}

# Restart the keyboard (a systemd user service) so that it loads the new
# files: systemctl-user (Sailfish's systemd package) runs systemctl --user for
# the logged-in user. %posttrans: after the whole upgrade, old files removed.
%posttrans
systemctl-user try-restart maliit-server.service || :

%postun
if [ $1 -eq 0 ]; then
    systemctl-user try-restart maliit-server.service || :
fi

%posttrans languages-latin
systemctl-user try-restart maliit-server.service || :

%postun languages-latin
if [ $1 -eq 0 ]; then
    systemctl-user try-restart maliit-server.service || :
fi

%posttrans languages-latin-experimental
systemctl-user try-restart maliit-server.service || :

%postun languages-latin-experimental
if [ $1 -eq 0 ]; then
    systemctl-user try-restart maliit-server.service || :
fi

%posttrans languages-cyrillic
systemctl-user try-restart maliit-server.service || :

%postun languages-cyrillic
if [ $1 -eq 0 ]; then
    systemctl-user try-restart maliit-server.service || :
fi

%posttrans languages-greek
systemctl-user try-restart maliit-server.service || :

%postun languages-greek
if [ $1 -eq 0 ]; then
    systemctl-user try-restart maliit-server.service || :
fi

%if %{cjk}
%posttrans languages-chinese
systemctl-user try-restart maliit-server.service || :

%postun languages-chinese
if [ $1 -eq 0 ]; then
    systemctl-user try-restart maliit-server.service || :
fi
%endif

%files -f main-excludes.files
%license LICENSES/* THIRD-PARTY.md data/aosp/NOTICE
%{_libdir}/qt5/qml/Parrotfish
%{_datadir}/maliit/plugins/com/jolla/handlers/ParrotfishHandler.qml
%{_datadir}/maliit/plugins/com/jolla/handlers/parrotfish-keyboard.conf
%{_datadir}/maliit/plugins/com/jolla/ParrotfishHandler.qml
%{_datadir}/maliit/plugins/com/jolla/ParrotfishPlainHandler.qml
%{_datadir}/maliit/plugins/com/jolla/layouts/parrotfish*.qml
%{_datadir}/maliit/plugins/com/jolla/layouts/layouts_parrotfish.conf
%{_datadir}/maliit/plugins/com/jolla/layouts/parrotfish
%{_bindir}/parrotfish
%{_datadir}/translations/parrotfish-keyboard-*.qm
%{_datadir}/%{name}
# parrotfish-download; with devtools also pf-query and the benchmarks.
%{_libexecdir}/%{name}
%if %{voiceui}
%{_libexecdir}/%{name}-voice
%endif
%if %{voice}
%license voice/licenses/*
%{_libdir}/%{name}-voice
%{_datadir}/%{name}-voice
%endif
%if %{cjk}
%license build-cjk/licenses/* cjk/licenses/*
%{_libdir}/%{name}-cjk
%exclude %{_datadir}/%{name}/zh-Hans
%endif
%if %{cjkui}
%{_datadir}/maliit/plugins/com/jolla/handlers/ParrotfishCjkHandler.qml
%{_datadir}/maliit/plugins/com/jolla/ParrotfishCjkHandler.qml
%{_datadir}/maliit/plugins/com/jolla/layouts/layouts_parrotfish_cjk.conf
%endif

%files languages-latin -f latin.files
%license LICENSES/* THIRD-PARTY.md data/aosp/NOTICE

%files languages-latin-experimental -f latin-experimental.files
%license LICENSES/* THIRD-PARTY.md data/aosp/NOTICE

%files languages-cyrillic -f cyrillic.files
%license LICENSES/* THIRD-PARTY.md data/aosp/NOTICE

%if %{cjk}
%files languages-chinese
%license LICENSES/LGPL-2.1-or-later.txt THIRD-PARTY.md
%{_datadir}/%{name}/zh-Hans
%endif

%files languages-greek -f greek.files
%license LICENSES/* THIRD-PARTY.md data/aosp/NOTICE
