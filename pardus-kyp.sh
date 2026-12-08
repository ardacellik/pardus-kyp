#!/usr/bin/env bash
export DISPLAY="${DISPLAY:-:0}"; export XAUTHORITY="${XAUTHORITY:-/home/${SUDO_USER:-arda}/.Xauthority}"
# Pardus Kullanici ve Grup Yonetim Paneli (KYP) - Ana Baslatici

set -uo pipefail

ANA_DIZIN="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=/dev/null
source "${ANA_DIZIN}/lib/cekirdek.sh"
# shellcheck source=/dev/null
source "${ANA_DIZIN}/lib/tui.sh"
# shellcheck source=/dev/null
source "${ANA_DIZIN}/lib/gui.sh"

kullanim_goster() {
    cat << 'USAGE'
Kullanim: sudo ./pardus-kyp.sh [SECENEK]

Secenekler:
  -t, --tui             Terminal tabanli arayuzu (whiptail) baslatir
  -g, --gui             Masaustu grafik arayuzunu (zenity) baslatir
  -r, --otomatik-rapor  Etkilesimsiz sistem raporu olusturur (cron gorevleri icin)
  -h, --yardim          Bu kullanim bilgisini gosterir

Not: Secenek belirtilmezse etkilesimli arayuz secim ekrani acilir.
USAGE
}

arayuz_secim_ekrani() {
    if [[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]] && command -v zenity >/dev/null 2>&1; then
        local secim
        secim=$(whiptail --backtitle "Pardus Kullanici ve Grup Yonetim Paneli (KYP)" \
            --title "Arayuz Modu Secimi" \
            --menu "Calistirmak istediginiz arayuz turunu secin:" 15 66 2 \
            "tui" "Terminal Arayuzu (Whiptail - Klavye Odakli)" \
            "gui" "Grafik Arayuz (Zenity - Masaustu Pencereleri)" \
            3>&1 1>&2 2>&3) || exit 0

        if [[ "$secim" == "gui" ]]; then
            gui_ana_menu
        else
            tui_ana_menu
        fi
    else
        tui_ana_menu
    fi
}

main() {
    local arg="${1:-}"

    case "$arg" in
        -h|--yardim)
            kullanim_goster
            exit 0
            ;;
    esac

    if ! root_kontrol; then
        echo "Ornek kullanim: sudo $0 --tui  veya  sudo $0 --gui" >&2
        exit 1
    fi

    case "$arg" in
        -t|--tui)
            tui_ana_menu
            ;;
        -g|--gui)
            if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
                echo "HATA: Grafik ekran ortami (DISPLAY) algilanamadi. '--tui' modunu kullanin." >&2
                exit 1
            fi
            gui_ana_menu
            ;;
        -r|--otomatik-rapor)
            local rapor
            rapor="$(sistem_raporu_olustur)"
            echo "Otomatik sistem raporu olusturuldu: $rapor"
            ;;
        "")
            arayuz_secim_ekrani
            ;;
        *)
            echo "HATA: Bilinmeyen parametre ($arg)" >&2
            kullanim_goster
            exit 1
            ;;
    esac
}

main "$@"
