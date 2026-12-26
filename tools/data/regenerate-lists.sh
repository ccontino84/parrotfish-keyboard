#!/bin/sh
# SPDX-FileCopyrightText: 2026 ccontino84
# SPDX-License-Identifier: LGPL-2.1-or-later
#
# Regenerates data/rules/<lang>.{respellings,misspellings,supplement,forms,boost}, the starting
# next-word data data/pairs/<lang>.tsv.gz and the test lists
# tests/data/unknown-<lang>.txt from the sentence corpora.
#
#   tools/data/regenerate-lists.sh CORPUS_DIR [--fetch | --reuse-counts] [LANG...]
#
# --fetch downloads Common Voice (sparse clone), the Tatoeba exports, for
# Polish the NKJP n-grams and the SGJP inflection data, and for the
# news-text languages (newstext) the Leipzig corpora and ParlaMint, for
# Serbian srWaC and srLex, into CORPUS_DIR first. --reuse-counts keeps the word counts made by an earlier run
# (CORPUS_DIR/<src>-{cv,tatoeba,all}.tsv; the Catalan, Vietnamese and Serbian
# wordlists are always rebuilt): not after a change of what counts as a word.
# Without LANG, all languages. Both Serbian wordlists are made with sr_Latn,
# from its counts: give sr and sr_Latn together.
# Review the diff of data/rules afterwards.
set -eu
C=$1
shift
cd "$(dirname "$0")/../.."
mkdir -p "$C" build/data

ALL="en it de es fr pt_BR pt_PT nl sv da nb ro fi pl cs sl hr ru uk bg el ca vi sr sr_Latn"
# The languages whose common words stay out of the others' supplements
# (find-supplement.py --other). Not a new language: its list would also take
# out words they share (WhatsApp, app), Vietnamese's short syllables and
# Serbian's Croatian words theirs.
OTHERS="en it de es fr pt_BR pt_PT nl sv da nb ro fi pl cs sl hr ru uk bg el"
# Polish word forms (sgjp-forms.py): Morfeusz 2's SGJP data of this date.
SGJP=sgjp-20261115
# Word forms and pairs from news and parliament text (corpus-ngrams.py):
# FOLDER PARLAMINT LEIPZIG... of a language, in CORPUS_DIR/FOLDER/: Leipzig
# news corpora and ParlaMint 5.0 (hdl.handle.net/11356/2004; ro has none: -).
# Serbian: a part of the web corpus srWaC (hdl.handle.net/11356/1063) for
# Leipzig's; both its alphabets are counted from the same archives (newsfiles).
newstext() {
    case $1 in
        fi) echo finnish ParlaMint-FI fin_news_2020_1M fin_news_2022_1M fin_newscrawl_2017_1M ;;
        sv) echo swedish ParlaMint-SE swe_news_2020_1M swe_news_2022_1M swe_news_2023_1M ;;
        nb) echo norwegian ParlaMint-NO nob_news_2013_1M nob_newscrawl_2019_1M ;;
        ro) echo romanian - ron_news_2020_1M ron_news_2022_1M ron_news_2024_1M ;;
        el) echo greek ParlaMint-GR ell_news_2022_1M ell_news_2023_1M ell_news_2024_1M ;;
        hr) echo croatian ParlaMint-HR hrv_newscrawl_2011_1M hrv_newscrawl_2016_1M hrv_news_2020_1M ;;
        bg) echo bulgarian ParlaMint-BG bul_news_2020_1M bul_news_2022_1M ;;
        ca) echo catalan ParlaMint-ES-CT cat_news_2019_300K cat_news_2020_300K cat_news_2022_300K cat_newscrawl_2016_1M \
            cat-ad_web_2017_1M ;;
        vi) echo vietnamese - vie_news_2020_1M vie_news_2022_1M ;;
        sr) echo serbian/cyrillic ParlaMint-RS srWaC1.1.01 ;;
        sr_Latn) echo serbian/latin ParlaMint-RS srWaC1.1.01 ;;
    esac
}
newsdir() { echo "$C/$(newstext $1 | cut -d' ' -f1)"; }
newsparlamint() { newstext $1 | cut -d' ' -f2; }
newsleipzig() { newstext $1 | cut -d' ' -f3-; }
# Its archives.
newsfiles() {
    case $1 in
        sr*) echo "$C/serbian/srWaC1.1.01.xml.gz" "$C/serbian/ParlaMint-RS.tgz" ;;
        *) for n in $(newsleipzig $1); do echo "$(newsdir $1)/$n.tar.gz"; done
           [ "$(newsparlamint $1)" = - ] || echo "$(newsdir $1)/$(newsparlamint $1).tgz" ;;
    esac
}
CLARIN=https://www.clarin.si/repository/xmlui/bitstream/handle/11356
PARLAMINT=$CLARIN/2004
CA_OTHER=y,los,las,por,para,pero,con,muy,está,también,como,su,sus,fue,más,cuando,desde,este,esta,ese,eso,hay,porque,había,usted,ustedes,nos,le,the,of,and,to,is,with,for,that,this,are,was,be,have,it,you,at,et,est,une,dans,pour,avec,sur,du,au,aux,je,vous,nous,ce,sont,mais
# How each text is read: the Swedish speeches of ParlaMint-FI and the Nynorsk
# ones of ParlaMint-NO left out, Romanian ş ţ as ș ț; ParlaMint-ES-CT's
# Catalan segments only, and sentences in Spanish, English or French left out.
newsoptions() {
    case $1 in
        fi) echo --other-words och,att,är,som,det,för,inte,på,med,av,den,ett,jag,vi,har,till,om ;;
        nb) echo --speech-lang nb ;;
        ro) echo --fix comma-below ;;
        ca) echo --segment-lang ca --other-words $CA_OTHER ;;
        *) textoptions $1 ;;
    esac
}
# How Common Voice and Tatoeba text is read too: Vietnamese tones in the old
# place (hoà as hòa), Serbian in the list's alphabet.
textoptions() {
    case $1 in vi) echo --fix old-tones ;; sr) echo --fix cyrillic ;; sr_Latn) echo --fix latin ;; esac
}
# The word forms taken from it (corpus-forms.py; ro: none, only the pairs).
# nb: not the words of the Nynorsk speeches.
newsforms() {
    case $1 in
        fi) echo --other "$(aosp en)" --other "$(aosp sv)" ;;
        sv|el) echo --other "$(aosp en)" ;;
        hr) echo --other "$(aosp en)" --min-count 20 ;;
        nb) echo --other "$(aosp en)" --min-count 20 --other-text "$(newsdir nb)/other-words.tsv" ;;
        bg) echo --other "$(aosp ru)" --acronym-min 1000 --no-stretched ;;
    esac
}

# The corpus language of a dictionary: both Portuguese lists share one.
src() { case $1 in pt_*) echo pt ;; *) echo $1 ;; esac; }
cvdir() { case $1 in sv) echo sv-SE ;; nb) echo nb-NO ;; sr_Latn) echo sr ;; *) src $1 ;; esac; }
# The wordlist of a language (data/CMakeLists.txt): AOSP's, sl's from
# Sloleks, uk's, bg's, ca's and vi's from Leipzig counts, sr's from srLex.
aosp() {
    case $1 in
        en) echo data/aosp/en_US_wordlist.combined.gz ;; sl) echo data/sloleks/sl_wordlist.combined.gz ;;
        uk|bg|ca|vi) echo data/leipzig/$1_wordlist.combined.gz ;;
        sr|sr_Latn) echo data/srlex/$1_wordlist.combined.gz ;;
        *) echo data/aosp/$1_wordlist.combined.gz ;;
    esac
}
tatoeba() {
    case $(src $1) in
        en) echo eng ;; it) echo ita ;; de) echo deu ;; es) echo spa ;; fr) echo fra ;; pt) echo por ;;
        nl) echo nld ;; sv) echo swe ;; da) echo dan ;; nb) echo nob ;; ro) echo ron ;; fi) echo fin ;;
        pl) echo pol ;; cs) echo ces ;; sl) echo slv ;; hr) echo hrv ;;
        ru) echo rus ;; uk) echo ukr ;; bg) echo bul ;; el) echo ell ;; ca) echo cat ;; vi) echo vie ;; sr|sr_Latn) echo srp ;;
    esac
}
# Common Voice files that are not running text: lists of foreign phrases,
# places, addresses and single words.
cvfiles() {
    ls "$C"/cv/server/data/$(cvdir $1)/*.txt | grep -v -e DictionaryofForeignPhrases -e countries-and-cities \
        -e german-cities -e singleword-benchmark -e /addresses- -e lulucmy-places -e ofis_publik
}

if [ "${1:-}" = "--fetch" ]; then
    shift
    if [ ! -d "$C/cv" ]; then
        git clone --depth 1 --filter=blob:none --sparse https://github.com/common-voice/common-voice "$C/cv"
        git -C "$C/cv" sparse-checkout set $(for l in $ALL; do echo server/data/$(cvdir $l); done | sort -u)
    fi
    for t in $(for l in $ALL; do tatoeba $l; done | sort -u); do
        curl -sSfL -o "$C/${t}_sentences.tsv.bz2" \
            "https://downloads.tatoeba.org/exports/per_language/$t/${t}_sentences.tsv.bz2"
    done
    mkdir -p "$C/nkjp-ngrams" "$C/$SGJP"
    for n in 1 2; do
        curl -sSfL -o "$C/nkjp-ngrams/${n}grams.gz" \
            "https://zil.ipipan.waw.pl/NKJPNGrams?action=AttachFile&do=get&target=${n}grams.gz"
    done
    curl -sSfL -o "$C/$SGJP/$SGJP.tab.gz" "https://download.sgjp.pl/morfeusz/${SGJP#sgjp-}/$SGJP.tab.gz"
    rm -f "$C/nkjp-ngrams/words.tsv"
    for l in $ALL; do
        [ -n "$(newstext $l)" ] || continue
        mkdir -p "$(newsdir $l)"
        for f in $(newsfiles $l); do
            n=$(basename "$f")
            case $n in
                ParlaMint-*) u=$PARLAMINT/$n ;;
                srWaC*) u="$CLARIN/1063/$n?sequence=3&isAllowed=y" ;;
                *) u=https://downloads.wortschatz-leipzig.de/corpora/$n ;;
            esac
            # Both Serbian alphabets read the same archives.
            [ $l = sr ] || curl -sSfL -o "$f" "$u"
        done
        rm -f "$(newsdir $l)/words.tsv"
    done
    curl -sSfL -o "$C/serbian/srLex_v1.3.gz" "$CLARIN/1233/srLex_v1.3.gz?sequence=3&isAllowed=y"
fi
COUNT=1
if [ "${1:-}" = "--reuse-counts" ]; then
    shift
    COUNT=
fi
LANGS=${*:-$ALL}
echo "Common Voice commit: $(git -C "$C/cv" rev-parse HEAD)"

# The test sentences (tests/data) are left out of every count.
exclude() { echo "--exclude tests/data/sentences-$(src $1).txt --exclude tests/data/tatoeba-$(src $1).txt"; }

for s in $(for l in $LANGS; do src $l; done | sort -u); do
    [ -n "$COUNT" ] || break
    t="$C/$(tatoeba $s)_sentences.tsv.bz2"
    python3 -I tools/data/count-words.py "$C/$s-cv.tsv" $(cvfiles $s) $(exclude $s) $(textoptions $s) &
    python3 -I tools/data/count-words.py "$C/$s-tatoeba.tsv" "$t" $(exclude $s) $(textoptions $s) &
    python3 -I tools/data/count-words.py "$C/$s-all.tsv" $(cvfiles $s) "$t" $(exclude $s) $(textoptions $s) &
done
wait

# The Catalan wordlist first: its lists below read it. Spanish,
# French and English words of names and quotes are left out (--foreign).
case " $LANGS " in *" ca "*)
    python3 -I tools/data/leipzig-wordlist.py ca "$(aosp es)" "$(aosp ca)" \
        $(for n in $(newsleipzig ca); do echo "$(newsdir ca)/$n.tar.gz"; done) "$(newsdir ca)/$(newsparlamint ca).tgz" \
        $(exclude ca) --foreign "$(aosp es)" --foreign "$(aosp fr)" --foreign "$(aosp en)" --foreign-ratio 100 \
        --foreign-floor 500 --other-words $CA_OTHER ;;
esac
# The Vietnamese one, of syllables (leipzig-wordlist.py), English function
# words left out (of, and).
case " $LANGS " in *" vi "*)
    python3 -I tools/data/leipzig-wordlist.py vi log "$(aosp vi)" \
        $(for n in $(newsleipzig vi); do echo "$(newsdir vi)/$n.tar.gz"; done) $(exclude vi) --min-count 20 \
        --keep data/rules/vi.keep --foreign "$(aosp en)" --foreign-ratio 100 --foreign-floor 1000 ;;
esac

# The news and parliament counts, again unless --reuse-counts: they leave
# out the test sentences.
for l in $LANGS; do
    [ -n "$(newstext $l)" ] || continue
    d=$(newsdir $l)
    # --speech-lang also writes other-words.tsv.
    { [ -z "$COUNT" ] && [ -f "$d/words.tsv" ] && [ -f "$d/pairs.tsv" ] &&
        case " $(newsoptions $l) " in *" --speech-lang "*) [ -f "$d/other-words.tsv" ] ;; esac; } ||
        python3 -I tools/data/corpus-ngrams.py "$d" $(newsfiles $l) $(exclude $l) $(newsoptions $l)
done

# The two Serbian wordlists, from sr_Latn's counts.
case " $LANGS " in *" sr_Latn "*)
    python3 -I tools/data/serbian-wordlist.py "$C/serbian/srLex_v1.3.gz" data/aosp/sr_wordlist.combined.gz \
        "$(aosp en)" "$(newsdir sr_Latn)/words.tsv" data/rules/sr_Latn.keep "$(aosp sr_Latn)" "$(aosp sr)" ;;
esac

for l in $LANGS; do
    s=$(src $l)
    # The other Portuguese list is the same language.
    others=""
    for m in $OTHERS; do
        [ $(src $m) = $s ] || others="$others --other $(aosp $m) --other-counts $C/$(src $m)-all.tsv"
    done
    # Old spellings first: the other lists read the dictionary with them.
    python3 -I tools/data/find-respellings.py $l "$(aosp $l)" "$C/$s-all.tsv" data/rules data/rules/$l.respellings
    python3 -I tools/data/find-accent-misspellings.py $l "$(aosp $l)" "$C/$s-all.tsv" data/rules data/rules/$l.misspellings
    python3 -I tools/data/find-supplement.py $l "$(aosp $l)" "$C/$s-cv.tsv" "$C/$s-tatoeba.tsv" data/rules \
        data/rules/$l.supplement $others
    if [ $l = pl ]; then
        [ -f "$C/nkjp-ngrams/words.tsv" ] && [ -f "$C/nkjp-ngrams/pairs.tsv" ] ||
            python3 -I tools/data/nkjp-ngrams.py "$C/nkjp-ngrams"
        python3 -I tools/data/sgjp-forms.py "$C/$SGJP/$SGJP.tab.gz" "$C/nkjp-ngrams/words.tsv" "$(aosp $l)" \
            data/rules/$l.supplement data/rules/$l.forms
    elif [ -n "$(newsforms $l)" ]; then
        python3 -I tools/data/corpus-forms.py "$(newsdir $l)/words.tsv" "$(aosp $l)" data/rules $l data/rules/$l.forms \
            $(newsforms $l)
    else
        python3 -I tools/data/complete-paradigms.py $l "$(aosp $l)" data/rules/$l.supplement "$C/$s-all.tsv" \
            data/rules data/rules/$l.forms
    fi
    python3 -I tools/data/find-boosts.py $l "$(aosp $l)" data/rules/$l.supplement "$C/$s-tatoeba.tsv" data/rules \
        data/rules/$l.boost
    python3 -I tools/data/make-oov-list.py $l "$C/$s-cv.tsv" "$C/$s-tatoeba.tsv" "$(aosp $l)" data/rules \
        tests/data/unknown-$l.txt $(case $l in da|bg) echo --no-cv ;; esac)
done

# Word pairs counted elsewhere, added to a language's own (count-pairs.py):
# sl, the Kres corpus n-grams 2.0 (CC BY-SA 4.0, hdl.handle.net/11356/1193:
# all_1-5-grams_Kres.zip, its 2-gram file, in CORPUS_DIR/kres/); pl, the
# NKJP n-grams (CC BY, nkjp-ngrams.py), with the SGJP forms as known words;
# the languages with news and parliament text, its pairs (CC BY,
# corpus-ngrams.py), with the forms from it as known words.
morepairs() {
    case $1 in
        sl) echo "--bigrams $C/kres/kres_lc_c-no_n-2_t-1_x-1.txt --corpus-weight 300" ;;
        pl) echo "--bigrams $C/nkjp-ngrams/pairs.tsv --corpus-weight 100 --min-count 100 --forms data/rules/pl.forms" ;;
        # Syllables: many follow each one (người: Việt, dân, dùng...).
        vi) echo "--bigrams $(newsdir vi)/pairs.tsv --corpus-weight 100 --min-count 30 --next 256" ;;
        *) [ -z "$(newstext $1)" ] ||
            echo "--bigrams $(newsdir $1)/pairs.tsv --corpus-weight 100 --min-count 30" \
                $([ -z "$(newsforms $1)" ] || echo --forms data/rules/$1.forms) ;;
    esac
}
for l in $LANGS; do
    python3 -I tools/data/count-pairs.py data/pairs/$l.tsv.gz "$(aosp $l)" data/rules/$l.supplement data/rules \
        $(cvfiles $l) "$C/$(tatoeba $l)_sentences.tsv.bz2" $(exclude $l) --respellings data/rules/$l.respellings \
        --names data/rules/$l.stop \
        $(morepairs $l) $(textoptions $l) &
done
wait
