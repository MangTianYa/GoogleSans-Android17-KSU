#!/system/bin/sh
# POSIX awk-based idempotent font XML patcher for Android 15-17.
# Compatible with BusyBox awk and Android toybox/one-true-awk.

patch_android_font_xml() {
    local SRC="$1"
    local DST="$2"
    local MODE="$3" # "fallback" (font_fallback.xml) or "legacy" (fonts.xml)

    [ -f "$SRC" ] || return 1
    mkdir -p "${DST%/*}"

    awk -v mode="$MODE" '
    BEGIN {
        skip = 0
        in_target = 0
        in_italic_font = 0
        font_has_axis = 0
        inserted_fallback = 0
        comment_block = 0
    }
    function is_target_family(line) {
        if (line ~ /name="sans-serif"/ ||
            line ~ /name="sans-serif-condensed"/ ||
            line ~ /name="roboto"/ ||
            line ~ /name="roboto-flex"/ ||
            (line ~ /name="google-sans/ && line !~ /clock/)) {
            return 1
        }
        return 0
    }
    function record_name(line,    pos, rest, qpos, nm) {
        pos = index(line, "name=\"")
        if (pos > 0) {
            rest = substr(line, pos + 6)
            qpos = index(rest, "\"")
            if (qpos > 1) {
                nm = substr(rest, 1, qpos - 1)
                seen_names[nm] = 1
            }
        }
    }
    function emit_fallback_families() {
        if (inserted_fallback) return
        inserted_fallback = 1
        print "  <!-- GoogleSans-KSU-Start -->"
        if (mode == "fallback") {
            print "  <family lang=\"und-Cyrl,und-Grek\">"
            print "    <font supportedAxes=\"wght\" postScriptName=\"GoogleSans-Regular\">DroidSans.ttf</font>"
            print "  </family>"
            print "  <family>"
            print "    <font supportedAxes=\"wght,ital\" postScriptName=\"RobotoFB-Regular\">RobotoStatic-Regular.ttf</font>"
            print "  </family>"
        } else {
            print "  <family>"
            print "    <font weight=\"400\" style=\"normal\">DroidSans.ttf"
            print "      <axis tag=\"wght\" stylevalue=\"400\"/>"
            print "    </font>"
            print "    <font weight=\"500\" style=\"normal\">DroidSans.ttf"
            print "      <axis tag=\"wght\" stylevalue=\"500\"/>"
            print "    </font>"
            print "    <font weight=\"600\" style=\"normal\">DroidSans.ttf"
            print "      <axis tag=\"wght\" stylevalue=\"600\"/>"
            print "    </font>"
            print "    <font weight=\"700\" style=\"normal\">DroidSans.ttf"
            print "      <axis tag=\"wght\" stylevalue=\"700\"/>"
            print "    </font>"
            print "  </family>"
            print "  <family>"
            print "    <font weight=\"400\" style=\"normal\">RobotoStatic-Regular.ttf</font>"
            print "    <font weight=\"500\" style=\"normal\">RobotoStatic-Regular.ttf"
            print "      <axis tag=\"wght\" stylevalue=\"500\"/>"
            print "    </font>"
            print "    <font weight=\"700\" style=\"normal\">RobotoStatic-Regular.ttf"
            print "      <axis tag=\"wght\" stylevalue=\"700\"/>"
            print "    </font>"
            print "    <font weight=\"400\" style=\"italic\">RobotoStatic-Regular.ttf"
            print "      <axis tag=\"ital\" stylevalue=\"1\"/>"
            print "    </font>"
            print "    <font weight=\"700\" style=\"italic\">RobotoStatic-Regular.ttf"
            print "      <axis tag=\"wght\" stylevalue=\"700\"/>"
            print "      <axis tag=\"ital\" stylevalue=\"1\"/>"
            print "    </font>"
            print "  </family>"
        }
        print "  <!-- GoogleSans-KSU-End -->"
    }
    function emit_missing_aliases() {
        if (!("google-sans-flex" in seen_names) || !("google-sans-flex-medium" in seen_names) || !("google-sans-flex-clock" in seen_names)) {
            print "  <!-- GoogleSans-KSU-Start -->"
            if (!("google-sans-flex" in seen_names)) {
                print "  <alias name=\"google-sans-flex\" to=\"sans-serif\"/>"
            }
            if (!("google-sans-flex-medium" in seen_names)) {
                print "  <alias name=\"google-sans-flex-medium\" to=\"sans-serif\" weight=\"500\"/>"
            }
            if (!("google-sans-flex-clock" in seen_names)) {
                print "  <alias name=\"google-sans-flex-clock\" to=\"sans-serif\"/>"
            }
            print "  <!-- GoogleSans-KSU-End -->"
        }
    }
    {
        if ($0 ~ /<!-- GoogleSans-KSU-Start -->/) {
            skip = 1
            next
        }
        if (skip) {
            if ($0 ~ /<!-- GoogleSans-KSU-End -->/) {
                skip = 0
            }
            next
        }

        if (comment_block) {
            if ($0 ~ /-->/) comment_block = 0
            print $0
            next
        }
        if ($0 ~ /<!--/ && $0 !~ /-->/) {
            comment_block = 1
            print $0
            next
        }
        if ($0 ~ /^[ \t]*<!--.*-->[ \t]*$/) {
            print $0
            next
        }

        if ($0 ~ /<family[ \t]/ || $0 ~ /<alias[ \t]/) {
            record_name($0)
        }

        if (!inserted_fallback && $0 ~ /^[ \t]*<family(>|[ \t]+lang=)/) {
            emit_fallback_families()
        }

        if ($0 ~ /<family[ \t]/ && is_target_family($0)) {
            in_target = 1
        }

        if (in_target) {
            gsub(/MiSansVF_Overlay\.ttf/, "Roboto-Regular.ttf")
            gsub(/MiSansVF\.ttf/, "Roboto-Regular.ttf")
            gsub(/MiSansTCVF\.ttf/, "Roboto-Regular.ttf")
            gsub(/SysSans-En-Regular\.ttf/, "Roboto-Regular.ttf")
            gsub(/SysFont-Regular\.ttf/, "Roboto-Regular.ttf")
            gsub(/SysFont-Static-Regular\.ttf/, "Roboto-Regular.ttf")
            gsub(/VivoFont\.ttf/, "Roboto-Regular.ttf")
            gsub(/SEC-VF\.ttf/, "Roboto-Regular.ttf")

            if ($0 ~ /<font[ \t]/ && $0 ~ /style="italic"/) {
                if ($0 ~ /<\/font>/) {
                    if ($0 !~ /<axis/) {
                        gsub(/Roboto-Italic\.ttf/, "Roboto-Regular.ttf<axis tag=\"slnt\" stylevalue=\"-10.0\"/>")
                        gsub(/GoogleSans-Italic\.ttf/, "Roboto-Regular.ttf<axis tag=\"slnt\" stylevalue=\"-10.0\"/>")
                        gsub(/GoogleSansText-Italic\.ttf/, "Roboto-Regular.ttf<axis tag=\"slnt\" stylevalue=\"-10.0\"/>")
                    }
                } else {
                    in_italic_font = 1
                    font_has_axis = 0
                }
            }

            if ($0 ~ /tag="ital"/) {
                font_has_axis = 1
                if ($0 ~ /stylevalue="1(\.0)?"/) {
                    gsub(/tag="ital"/, "tag=\"slnt\"")
                    gsub(/stylevalue="1\.0"/, "stylevalue=\"-10.0\"")
                    gsub(/stylevalue="1"/, "stylevalue=\"-10.0\"")
                } else if ($0 ~ /stylevalue="0(\.0)?"/) {
                    gsub(/tag="ital"/, "tag=\"slnt\"")
                    gsub(/stylevalue="0"/, "stylevalue=\"0.0\"")
                }
            } else if ($0 ~ /<axis[ \t]/) {
                font_has_axis = 1
                if ($0 ~ /tag="slnt"/) {
                    font_has_axis = 1
                }
            }

            if (in_italic_font) {
                gsub(/Roboto-Italic\.ttf/, "Roboto-Regular.ttf")
                gsub(/GoogleSans-Italic\.ttf/, "Roboto-Regular.ttf")
                gsub(/GoogleSansText-Italic\.ttf/, "Roboto-Regular.ttf")
                if ($0 ~ /<\/font>/) {
                    if (!font_has_axis) {
                        gsub(/<\/font>/, "<axis tag=\"slnt\" stylevalue=\"-10.0\"/></font>")
                    }
                    in_italic_font = 0
                    font_has_axis = 0
                }
            }
        }

        if (in_target && $0 ~ /<\/family>/) {
            in_target = 0
            in_italic_font = 0
            font_has_axis = 0
        }

        if ($0 ~ /<\/familyset>/) {
            if (!inserted_fallback) {
                emit_fallback_families()
            }
            emit_missing_aliases()
        }

        print $0
    }
    ' "$SRC" > "${DST}.tmp" && mv -f "${DST}.tmp" "$DST"
}

patch_customization_xml() {
    local SRC="$1"
    local DST="$2"

    [ -f "$SRC" ] || return 1
    mkdir -p "${DST%/*}"

    awk '
    BEGIN { in_clock = 0; in_italic_font = 0; font_has_axis = 0 }
    {
        if ($0 ~ /<family[ \t]/ && $0 ~ /clock/) {
            in_clock = 1
        }
        if (!in_clock) {
            if ($0 ~ /<font[ \t]/ && $0 ~ /style="italic"/ && $0 !~ /<\/font>/) {
                in_italic_font = 1
                font_has_axis = 0
            }
            if ($0 ~ /tag="ital"/ && $0 ~ /stylevalue="1(\.0)?"/) {
                font_has_axis = 1
                gsub(/tag="ital"/, "tag=\"slnt\"")
                gsub(/stylevalue="1\.0"/, "stylevalue=\"-10.0\"")
                gsub(/stylevalue="1"/, "stylevalue=\"-10.0\"")
            } else if ($0 ~ /<axis[ \t]/) {
                font_has_axis = 1
            }
            if ($0 ~ /style="italic"/ && $0 ~ /<\/font>/ && $0 !~ /<axis/) {
                gsub(/GoogleSans-Italic\.ttf/, "GoogleSans-Regular.ttf<axis tag=\"slnt\" stylevalue=\"-10.0\"/>")
                gsub(/GoogleSansText-Italic\.ttf/, "GoogleSansText-Regular.ttf<axis tag=\"slnt\" stylevalue=\"-10.0\"/>")
                gsub(/Roboto-Italic\.ttf/, "Roboto-Regular.ttf<axis tag=\"slnt\" stylevalue=\"-10.0\"/>")
            }
            if (in_italic_font) {
                gsub(/GoogleSans-Italic\.ttf/, "GoogleSans-Regular.ttf")
                gsub(/GoogleSansText-Italic\.ttf/, "GoogleSansText-Regular.ttf")
                gsub(/Roboto-Italic\.ttf/, "Roboto-Regular.ttf")
                if ($0 ~ /<\/font>/) {
                    if (!font_has_axis) {
                        gsub(/<\/font>/, "<axis tag=\"slnt\" stylevalue=\"-10.0\"/></font>")
                    }
                    in_italic_font = 0
                    font_has_axis = 0
                }
            }
            gsub(/OplusSansText-[A-Za-z0-9_]+\.ttf/, "Roboto-Regular.ttf")
            gsub(/OplusSansDisplay-[A-Za-z0-9_]+\.ttf/, "Roboto-Regular.ttf")
            gsub(/SlateForOnePlus-[A-Za-z0-9_]+\.ttf/, "Roboto-Regular.ttf")
            gsub(/SysSans-En-Regular\.ttf/, "Roboto-Regular.ttf")
        }
        if (in_clock && $0 ~ /<\/family>/) {
            in_clock = 0
        }
        print $0
    }
    ' "$SRC" > "${DST}.tmp" && mv -f "${DST}.tmp" "$DST"
}
