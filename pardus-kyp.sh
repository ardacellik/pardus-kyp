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
Kullanim: sudo ./pardus-kyp.sh [SECENEK] [PARAMETRELER]

Arayuz ve Genel Secenekler:
  -t, --tui                                     Terminal tabanli arayuzu (whiptail) baslatir
  -g, --gui                                     Masaustu grafik arayuzunu (zenity) baslatir
  --bagimlilik-kontrol                          Gerekli sistem araclarini kontrol eder
  -h, --yardim                                  Bu kullanim bilgisini gosterir

Listeleme ve Denetim (CLI):
  --kullanicilari-listele                       Sistem kullanicilarini listeler
  --gruplari-listele                            Sistem gruplarini listeler
  --detay <kullanici>                           Kullanici id, grup ve kilit durumunu gosterir
  --oturum-acanlar                              Oturum acabilen kullanicilari listeler
  --guvenlik-denetimi                           UID 0, sudo ve kilitli hesaplari denetler
  --log-ozeti                                   Islem loglarinin ozetini gosterir

Kullanici ve Grup Yonetimi (CLI):
  --kullanici-ekle <ad> <sifre> [grup] [kabuk]  Yeni kullanici olusturur
  --kullanici-sil <ad> [evet|hayir]             Kullaniciyi siler (varsayilan ev dizini sil: evet)
  --sifre-degistir <ad> <yeni_sifre>            Kullanici sifresini gunceller
  --kilitle <ad>                                Kullanici hesabini kilitler
  --kilit-ac <ad>                               Kilitli kullanici hesabini acar
  --kabuk-degistir <ad> <kabuk>                 Kullanicinin oturum kabugunu degistirir
  --grup-olustur <grup>                         Yeni grup olusturur
  --grup-sil <grup>                             Mevcut grubu siler
  --gruba-ekle <kullanici> <grup>               Kullaniciyi gruba ekler
  --gruptan-cikar <kullanici> <grup>            Kullaniciyi gruptan cikarir

CSV, Rapor ve Cron Otomasyonu (CLI):
  --csv-ice-aktar <dosya>                       CSV dosyasindan toplu kullanici ekler
  --csv-disa-aktar [hedef_dosya]                Kullanici listesini CSV olarak disa aktarir
  -r, --otomatik-rapor [hedef_dosya]            Etkilesimsiz sistem raporu olusturur
  --cron-ayarla [cron_ifadesi]                  Otomatik rapor cron gorevini ekler
  --cron-kaldir                                 Zamanlanmis rapor cron gorevini kaldirir
  --cron-durum                                  Mevcut cron gorev durumunu gosterir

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
        --bagimlilik-kontrol)
            if bagimlilik_kontrol; then
                echo "Tum bagimliliklar mevcut."
                exit 0
            fi
            exit 1
            ;;
    esac

    if ! root_kontrol; then
        echo "Ornek kullanim: sudo $0 --tui  veya  sudo $0 --gui  veya  sudo $0 --guvenlik-denetimi" >&2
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
            rapor="$(sistem_raporu_olustur "${2:-}")" || exit 1
            echo "Otomatik sistem raporu olusturuldu: $rapor"
            ;;
        --kullanicilari-listele)
            kullanicilari_listele || exit 1
            ;;
        --gruplari-listele)
            gruplari_listele || exit 1
            ;;
        --detay)
            if [[ $# -lt 2 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --detay <kullanici>" >&2
                exit 1
            fi
            kullanici_detay_getir "$2" || exit 1
            ;;
        --oturum-acanlar)
            oturum_acan_kullanicilari_listele || exit 1
            ;;
        --guvenlik-denetimi)
            guvenlik_denetimi || exit 1
            ;;
        --log-ozeti)
            log_ozeti_getir || exit 1
            ;;
        --kullanici-ekle)
            if [[ $# -lt 3 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --kullanici-ekle <ad> <sifre> [ek_grup] [kabuk]" >&2
                exit 1
            fi
            sifre_uzunluk_kontrol "$3" || exit 1
            kullanici_ekle "$2" "$3" "${4:-}" "${5:-}" || exit 1
            ;;
        --kullanici-sil)
            if [[ $# -lt 2 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --kullanici-sil <ad> [evet|hayir]" >&2
                exit 1
            fi
            kullanici_sil "$2" "${3:-evet}" || exit 1
            ;;
        --sifre-degistir)
            if [[ $# -lt 3 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --sifre-degistir <ad> <yeni_sifre>" >&2
                exit 1
            fi
            sifre_uzunluk_kontrol "$3" || exit 1
            kullanici_sifre_degistir "$2" "$3" || exit 1
            ;;
        --kilitle)
            if [[ $# -lt 2 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --kilitle <ad>" >&2
                exit 1
            fi
            kullanici_durum_degistir "$2" "kilitle" || exit 1
            ;;
        --kilit-ac)
            if [[ $# -lt 2 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --kilit-ac <ad>" >&2
                exit 1
            fi
            kullanici_durum_degistir "$2" "ac" || exit 1
            ;;
        --kabuk-degistir)
            if [[ $# -lt 3 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --kabuk-degistir <ad> <kabuk>" >&2
                exit 1
            fi
            kullanici_kabuk_degistir "$2" "$3" || exit 1
            ;;
        --grup-olustur)
            if [[ $# -lt 2 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --grup-olustur <grup>" >&2
                exit 1
            fi
            grup_olustur "$2" || exit 1
            ;;
        --grup-sil)
            if [[ $# -lt 2 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --grup-sil <grup>" >&2
                exit 1
            fi
            grup_sil "$2" || exit 1
            ;;
        --gruba-ekle)
            if [[ $# -lt 3 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --gruba-ekle <kullanici> <grup>" >&2
                exit 1
            fi
            kullanici_gruba_ekle "$2" "$3" || exit 1
            ;;
        --gruptan-cikar)
            if [[ $# -lt 3 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --gruptan-cikar <kullanici> <grup>" >&2
                exit 1
            fi
            kullanici_gruptan_cikar "$2" "$3" || exit 1
            ;;
        --csv-ice-aktar)
            if [[ $# -lt 2 ]]; then
                echo "HATA: Eksik parametre. Kullanim: sudo $0 --csv-ice-aktar <dosya>" >&2
                exit 1
            fi
            csv_toplu_kullanici_ekle "$2" || exit 1
            ;;
        --csv-disa-aktar)
            local csv_dosya
            csv_dosya="$(kullanicilari_csv_disa_aktar "${2:-}")" || exit 1
            echo "Kullanici listesi CSV olarak disa aktarildi: $csv_dosya"
            ;;
        --cron-ayarla)
            cron_gorevi_ayarla "${2:-}" || exit 1
            ;;
        --cron-kaldir)
            cron_gorevi_kaldir || exit 1
            ;;
        --cron-durum)
            cron_durumu_getir || exit 1
            ;;
        "")
            arayuz_secim_ekrani
            ;;
        *)
            komut_hata_logla "Bilinmeyen parametre: $arg"
            echo "HATA: Bilinmeyen parametre ($arg)" >&2
            kullanim_goster
            exit 1
            ;;
    esac
}

main "$@"
