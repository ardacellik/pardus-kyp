#!/usr/bin/env bash
# Pardus Kullanici ve Grup Yonetim Paneli (KYP) - Terminal Arayuzu (whiptail)

TUI_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if ! declare -f kullanici_ekle >/dev/null 2>&1; then
    # shellcheck source=/dev/null
    source "${TUI_DIZINI}/cekirdek.sh"
fi

TUI_BASLIK="Pardus Kullanici ve Grup Yonetim Paneli (KYP)"

tui_bilgi() {
    local baslik="$1"
    local mesaj="$2"
    whiptail --backtitle "$TUI_BASLIK" --title "$baslik" --msgbox "$mesaj" 12 68
}

tui_onay() {
    local baslik="$1"
    local soru="$2"
    whiptail --backtitle "$TUI_BASLIK" --title "$baslik" --yesno "$soru" 10 65
}

tui_kullanici_sec() {
    local baslik="$1"
    local secenekler=()
    local k uid _ _ _ durum

    while IFS='|' read -r k uid _ _ _ durum; do
        [[ -n "$k" ]] && secenekler+=("$k" "UID: $uid | Durum: $durum")
    done < <(kullanicilari_listele)

    if [[ ${#secenekler[@]} -eq 0 ]]; then
        tui_bilgi "Bilgi" "Sistemde listelenecek normal kullanici bulunamadi."
        return 1
    fi

    local secilen
    secilen=$(whiptail --backtitle "$TUI_BASLIK" --title "$baslik" \
        --menu "Islem yapmak istediginiz kullaniciyi secin:" 18 68 10 \
        "${secenekler[@]}" 3>&1 1>&2 2>&3) || return 1

    printf '%s' "$secilen"
}

tui_grup_sec() {
    local baslik="$1"
    local secenekler=()
    local g gid uyeler

    while IFS='|' read -r g gid uyeler; do
        [[ -n "$g" ]] && secenekler+=("$g" "GID: $gid | Uyeler: $uyeler")
    done < <(gruplari_listele)

    if [[ ${#secenekler[@]} -eq 0 ]]; then
        tui_bilgi "Bilgi" "Sistemde listelenecek grup bulunamadi."
        return 1
    fi

    local secilen
    secilen=$(whiptail --backtitle "$TUI_BASLIK" --title "$baslik" \
        --menu "Islem yapmak istediginiz grubu secin:" 18 68 10 \
        "${secenekler[@]}" 3>&1 1>&2 2>&3) || return 1

    printf '%s' "$secilen"
}

tui_kullanicilari_goster() {
    local gecici
    gecici="$(mktemp /tmp/kyp_kullanicilar.XXXXXX)"

    {
        printf '%-16s %-7s %-7s %-20s %-14s %-8s\n' "KULLANICI" "UID" "GID" "EV DIZINI" "KABUK" "DURUM"
        printf '%s\n' "----------------------------------------------------------------------------"
        local k uid gid ev kabuk durum
        while IFS='|' read -r k uid gid ev kabuk durum; do
            printf '%-16s %-7s %-7s %-20s %-14s %-8s\n' "$k" "$uid" "$gid" "$ev" "$kabuk" "$durum"
        done < <(kullanicilari_listele)
    } > "$gecici"

    whiptail --backtitle "$TUI_BASLIK" --title "Sistemdeki Normal Kullanicilar" \
        --scrolltext --textbox "$gecici" 20 82
    rm -f "$gecici"
}

tui_kullanici_ekle() {
    local k_adi sifre sifre_tekrar ek_grup kabuk cikti

    k_adi=$(whiptail --backtitle "$TUI_BASLIK" --title "Yeni Kullanici Ekle" \
        --inputbox "Kullanici adini girin (orn: ahmet_yilmaz):" 10 60 3>&1 1>&2 2>&3) || return 0

    sifre=$(whiptail --backtitle "$TUI_BASLIK" --title "Yeni Kullanici Ekle" \
        --passwordbox "'$k_adi' icin sifre belirleyin (en az ${MIN_SIFRE_UZUNLUGU:-6} karakter):" 10 60 3>&1 1>&2 2>&3) || return 0

    sifre_tekrar=$(whiptail --backtitle "$TUI_BASLIK" --title "Yeni Kullanici Ekle" \
        --passwordbox "Sifreyi dogrulamak icin tekrar girin:" 10 60 3>&1 1>&2 2>&3) || return 0

    if [[ "$sifre" != "$sifre_tekrar" ]]; then
        tui_bilgi "Hata" "Girilen sifreler birbiriyle eslesmiyor."
        return 0
    fi

    ek_grup=$(whiptail --backtitle "$TUI_BASLIK" --title "Ek Grup Atamasi (Istege Bagli)" \
        --inputbox "Eklemek istediginiz ikincil grup adi (bos birakilabilir, orn: sudo):" 10 65 3>&1 1>&2 2>&3) || return 0

    kabuk=$(whiptail --backtitle "$TUI_BASLIK" --title "Giris Kabugu Secimi" \
        --menu "Kullanici icin varsayilan kabugu secin:" 15 62 4 \
        "/bin/bash" "Standart Bash Kabugu (Onerilen)" \
        "/bin/sh" "Temel Bourne Kabugu" \
        "/usr/sbin/nologin" "Etkilesimli Giris Kapali (Servis Hesabi)" \
        3>&1 1>&2 2>&3) || return 0

    if cikti=$(kullanici_ekle "$k_adi" "$sifre" "$ek_grup" "$kabuk" 2>&1); then
        tui_bilgi "Islem Basarili" "$cikti"
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_kullanici_sil() {
    local k_adi ev_sil="hayir" cikti
    k_adi=$(tui_kullanici_sec "Kullanici Sil") || return 0

    if ! tui_onay "Silme Onayi" "'$k_adi' kullanicisini sistemden silmek istediginize emin misiniz?"; then
        return 0
    fi

    if tui_onay "Ev Dizini" "'$k_adi' kullanicisina ait /home/$k_adi dizini de kalici olarak silinsin mi?"; then
        ev_sil="evet"
    fi

    if cikti=$(kullanici_sil "$k_adi" "$ev_sil" 2>&1); then
        tui_bilgi "Islem Basarili" "$cikti"
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_sifre_degistir() {
    local k_adi yeni_sifre tekrar cikti
    k_adi=$(tui_kullanici_sec "Kullanici Sifresi Degistir") || return 0

    yeni_sifre=$(whiptail --backtitle "$TUI_BASLIK" --title "Sifre Guncelle" \
        --passwordbox "'$k_adi' icin yeni sifreyi girin (en az ${MIN_SIFRE_UZUNLUGU:-6} karakter):" 10 62 3>&1 1>&2 2>&3) || return 0

    tekrar=$(whiptail --backtitle "$TUI_BASLIK" --title "Sifre Guncelle" \
        --passwordbox "Yeni sifreyi tekrar girin:" 10 62 3>&1 1>&2 2>&3) || return 0

    if [[ "$yeni_sifre" != "$tekrar" ]]; then
        tui_bilgi "Hata" "Girilen sifreler eslesmiyor."
        return 0
    fi

    if cikti=$(kullanici_sifre_degistir "$k_adi" "$yeni_sifre" 2>&1); then
        tui_bilgi "Islem Basarili" "$cikti"
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_durum_degistir() {
    local k_adi secim cikti
    k_adi=$(tui_kullanici_sec "Hesap Kilitle / Kilit Ac") || return 0

    secim=$(whiptail --backtitle "$TUI_BASLIK" --title "Hesap Durumu ($k_adi)" \
        --menu "Uygulamak istediginiz islemi secin:" 14 60 2 \
        "kilitle" "Kullanici hesabini kilitle (oturum acmayi engelle)" \
        "ac" "Kullanici hesap kilidini kaldir" \
        3>&1 1>&2 2>&3) || return 0

    if cikti=$(kullanici_durum_degistir "$k_adi" "$secim" 2>&1); then
        tui_bilgi "Islem Basarili" "'$k_adi' hesabi icin '$secim' islemi tamamlandi."
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_kabuk_degistir() {
    local k_adi yeni_kabuk cikti
    k_adi=$(tui_kullanici_sec "Kullanici Kabugu Degistir") || return 0

    yeni_kabuk=$(whiptail --backtitle "$TUI_BASLIK" --title "Kabuk Secimi ($k_adi)" \
        --menu "Yeni kabugu secin:" 15 62 3 \
        "/bin/bash" "Standart Bash Kabugu" \
        "/bin/sh" "Bourne Kabugu" \
        "/usr/sbin/nologin" "Giris Kapali (nologin)" \
        3>&1 1>&2 2>&3) || return 0

    if cikti=$(kullanici_kabuk_degistir "$k_adi" "$yeni_kabuk" 2>&1); then
        tui_bilgi "Islem Basarili" "$cikti"
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_kullanici_detay() {
    local k_adi cikti gecici
    k_adi=$(tui_kullanici_sec "Kullanici Detayi") || return 0

    if ! cikti=$(kullanici_detay_getir "$k_adi" 2>&1); then
        tui_bilgi "Hata" "$cikti"
        return 0
    fi

    gecici="$(mktemp /tmp/kyp_detay.XXXXXX)"
    printf '%s\n' "$cikti" > "$gecici"
    whiptail --backtitle "$TUI_BASLIK" --title "Kullanici Detayi ($k_adi)" \
        --scrolltext --textbox "$gecici" 16 78
    rm -f "$gecici"
}

tui_kullanici_menusu() {
    while true; do
        local secim
        secim=$(whiptail --backtitle "$TUI_BASLIK" --title "Kullanici Yonetimi" \
            --menu "Bir islem secin:" 19 68 9 \
            "1" "Sistemdeki Kullanicilari Listele" \
            "2" "Yeni Kullanici Ekle" \
            "3" "Kullanici Sil" \
            "4" "Kullanici Sifresi Degistir" \
            "5" "Hesap Kilitle / Kilidi Ac" \
            "6" "Kullanici Giris Kabugunu Degistir" \
            "7" "Kullanici Detayini Goruntule" \
            "0" "Ana Menuye Don" \
            3>&1 1>&2 2>&3) || break

        case "$secim" in
            1) tui_kullanicilari_goster ;;
            2) tui_kullanici_ekle ;;
            3) tui_kullanici_sil ;;
            4) tui_sifre_degistir ;;
            5) tui_durum_degistir ;;
            6) tui_kabuk_degistir ;;
            7) tui_kullanici_detay ;;
            0) break ;;
        esac
    done
}

tui_gruplari_goster() {
    local gecici
    gecici="$(mktemp /tmp/kyp_gruplar.XXXXXX)"

    {
        printf '%-20s %-8s %s\n' "GRUP ADI" "GID" "UYELER"
        printf '%s\n' "--------------------------------------------------------------------"
        local g gid uyeler
        while IFS='|' read -r g gid uyeler; do
            printf '%-20s %-8s %s\n' "$g" "$gid" "$uyeler"
        done < <(gruplari_listele)
    } > "$gecici"

    whiptail --backtitle "$TUI_BASLIK" --title "Sistem ve Ozel Gruplar" \
        --scrolltext --textbox "$gecici" 18 74
    rm -f "$gecici"
}

tui_grup_olustur() {
    local g_adi cikti
    g_adi=$(whiptail --backtitle "$TUI_BASLIK" --title "Yeni Grup Olustur" \
        --inputbox "Olusturulacak grup adini girin (orn: gelistiriciler):" 10 62 3>&1 1>&2 2>&3) || return 0

    if cikti=$(grup_olustur "$g_adi" 2>&1); then
        tui_bilgi "Islem Basarili" "$cikti"
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_grup_sil() {
    local g_adi cikti
    g_adi=$(tui_grup_sec "Grup Sil") || return 0

    if ! tui_onay "Grup Silme Onayi" "'$g_adi' grubunu silmek istediginize emin misiniz?"; then
        return 0
    fi

    if cikti=$(grup_sil "$g_adi" 2>&1); then
        tui_bilgi "Islem Basarili" "$cikti"
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_kullanici_gruba_ekle() {
    local k_adi g_adi cikti
    k_adi=$(tui_kullanici_sec "Gruba Eklenecek Kullanici") || return 0
    g_adi=$(tui_grup_sec "Hedef Grup Secimi") || return 0

    if cikti=$(kullanici_gruba_ekle "$k_adi" "$g_adi" 2>&1); then
        tui_bilgi "Islem Basarili" "$cikti"
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_kullanici_gruptan_cikar() {
    local k_adi g_adi cikti
    k_adi=$(tui_kullanici_sec "Gruptan Cikarilacak Kullanici") || return 0
    g_adi=$(tui_grup_sec "Cikarilacak Grup Secimi") || return 0

    if cikti=$(kullanici_gruptan_cikar "$k_adi" "$g_adi" 2>&1); then
        tui_bilgi "Islem Basarili" "$cikti"
    else
        tui_bilgi "Islem Basarisiz" "$cikti"
    fi
}

tui_grup_menusu() {
    while true; do
        local secim
        secim=$(whiptail --backtitle "$TUI_BASLIK" --title "Grup Yonetimi" \
            --menu "Bir islem secin:" 17 68 7 \
            "1" "Gruplari ve Uyelerini Listele" \
            "2" "Yeni Grup Olustur" \
            "3" "Grup Sil" \
            "4" "Kullaniciyi Gruba Ekle" \
            "5" "Kullaniciyi Gruptan Cikar" \
            "0" "Ana Menuye Don" \
            3>&1 1>&2 2>&3) || break

        case "$secim" in
            1) tui_gruplari_goster ;;
            2) tui_grup_olustur ;;
            3) tui_grup_sil ;;
            4) tui_kullanici_gruba_ekle ;;
            5) tui_kullanici_gruptan_cikar ;;
            0) break ;;
        esac
    done
}

tui_csv_toplu_ekle() {
    local varsayilan_csv="${PROJE_DIZINI}/ornek_kullanicilar.csv"
    local csv_yolu cikti

    csv_yolu=$(whiptail --backtitle "$TUI_BASLIK" --title "CSV ile Toplu Kullanici Ekleme" \
        --inputbox "CSV dosyasinin tam yolunu girin:" 10 68 "$varsayilan_csv" 3>&1 1>&2 2>&3) || return 0

    if [[ ! -f "$csv_yolu" ]]; then
        tui_bilgi "Hata" "Belirtilen dosya bulunamadi:\n$csv_yolu"
        return 0
    fi

    if ! tui_onay "Toplu Aktarim Onayi" "Secilen dosyadaki kullanicilar sisteme eklenecek:\n$csv_yolu\n\nDevam edilsin mi?"; then
        return 0
    fi

    if cikti=$(csv_toplu_kullanici_ekle "$csv_yolu" 2>&1); then
        tui_bilgi "Toplu Aktarim Sonucu" "$cikti"
    else
        tui_bilgi "Toplu Aktarim Hatasi" "$cikti"
    fi
}

tui_rapor_ve_log_menusu() {
    while true; do
        local secim
        secim=$(whiptail --backtitle "$TUI_BASLIK" --title "Raporlama, Guvenlik ve Loglar" \
            --menu "Bir islem secin:" 18 70 7 \
            "1" "Anlik Sistem Raporu Olustur ve Goruntule" \
            "2" "Islem Loglarini Goruntule" \
            "3" "Guvenlik ve Yetki Denetimi" \
            "4" "Log Ozetini Goruntule" \
            "5" "Kullanici Listesini CSV Disa Aktar" \
            "0" "Ana Menuye Don" \
            3>&1 1>&2 2>&3) || break

        case "$secim" in
            1)
                local rapor_yolu
                rapor_yolu="$(sistem_raporu_olustur)"
                whiptail --backtitle "$TUI_BASLIK" --title "Sistem Raporu ($rapor_yolu)" \
                    --scrolltext --textbox "$rapor_yolu" 22 84
                ;;
            2)
                local aktif_log="$LOG_DOSYASI"
                [[ ! -f "$aktif_log" && -f "/tmp/pardus-kyp.log" ]] && aktif_log="/tmp/pardus-kyp.log"
                if [[ -f "$aktif_log" ]]; then
                    whiptail --backtitle "$TUI_BASLIK" --title "Islem Loglari ($aktif_log)" \
                        --scrolltext --textbox "$aktif_log" 20 82
                else
                    tui_bilgi "Bilgi" "Henuz kaydedilmis bir log dosyasi bulunmuyor."
                fi
                ;;
            3)
                local denetim_gecici
                denetim_gecici="$(mktemp /tmp/kyp_denetim.XXXXXX)"
                guvenlik_denetimi > "$denetim_gecici" 2>&1
                whiptail --backtitle "$TUI_BASLIK" --title "Guvenlik ve Yetki Denetimi" \
                    --scrolltext --textbox "$denetim_gecici" 18 78
                rm -f "$denetim_gecici"
                ;;
            4)
                local ozet_gecici
                ozet_gecici="$(mktemp /tmp/kyp_log_ozet.XXXXXX)"
                log_ozeti_getir > "$ozet_gecici" 2>&1
                whiptail --backtitle "$TUI_BASLIK" --title "Log Ozeti" \
                    --scrolltext --textbox "$ozet_gecici" 16 84
                rm -f "$ozet_gecici"
                ;;
            5)
                local varsayilan_csv hedef_csv csv_cikti
                varsayilan_csv="${RAPOR_DIZINI:-/var/log/pardus-kyp-raporlar}/kullanicilar_$(date '+%Y%m%d_%H%M%S').csv"
                hedef_csv=$(whiptail --backtitle "$TUI_BASLIK" --title "CSV Disa Aktar" \
                    --inputbox "CSV dosyasinin kaydedilecegi tam yolu girin:" 10 72 "$varsayilan_csv" \
                    3>&1 1>&2 2>&3) || continue
                [[ -z "$hedef_csv" ]] && continue
                if csv_cikti=$(kullanicilari_csv_disa_aktar "$hedef_csv" 2>&1); then
                    tui_bilgi "CSV Disa Aktarim" "Kullanici listesi CSV olarak disa aktarildi:\n$csv_cikti"
                else
                    tui_bilgi "CSV Disa Aktarim Hatasi" "$csv_cikti"
                fi
                ;;
            0) break ;;
        esac
    done
}

tui_cron_menusu() {
    while true; do
        local secim durum
        durum="$(cron_durumu_getir)"

        secim=$(whiptail --backtitle "$TUI_BASLIK" --title "Otomatik Rapor Zamanlayici (Cron)" \
            --menu "Mevcut Durum: $durum\n\nBir islem secin:" 18 74 6 \
            "1" "Her Gun Saat 08:00 Icin Zamanla (0 8 * * *)" \
            "2" "Her Saat Basi Icin Zamanla (0 * * * *)" \
            "3" "Her Pazartesi Saat 09:00 Icin Zamanla (0 9 * * 1)" \
            "4" "Ozel Cron Zaman Ifadesi Gir" \
            "5" "Zamanlanmis Rapor Gorevini Kaldir" \
            "0" "Ana Menuye Don" \
            3>&1 1>&2 2>&3) || break

        local cikti=""
        case "$secim" in
            1) cikti=$(cron_gorevi_ayarla "0 8 * * *" 2>&1) || true ;;
            2) cikti=$(cron_gorevi_ayarla "0 * * * *" 2>&1) || true ;;
            3) cikti=$(cron_gorevi_ayarla "0 9 * * 1" 2>&1) || true ;;
            4)
                local ozel_cron
                ozel_cron=$(whiptail --backtitle "$TUI_BASLIK" --title "Ozel Cron Ifadesi" \
                    --inputbox "Cron zaman formatini girin (dk saat gun ay haftanin_gunu):" 10 68 "30 18 * * 5" 3>&1 1>&2 2>&3) || continue
                cikti=$(cron_gorevi_ayarla "$ozel_cron" 2>&1) || true
                ;;
            5) cikti=$(cron_gorevi_kaldir 2>&1) || true ;;
            0) break ;;
        esac

        [[ -n "$cikti" ]] && tui_bilgi "Cron Zamanlayici" "$cikti"
    done
}

tui_ana_menu() {
    while true; do
        local secim
        secim=$(whiptail --backtitle "$TUI_BASLIK" --title "Ana Menu" \
            --menu "Yonetim panelinden bir modul secin:" 18 68 7 \
            "1" "Kullanici Yonetimi (Ekle, Sil, Sifre, Kilit, Kabuk)" \
            "2" "Grup Yonetimi (Olustur, Sil, Uye Ekle/Cikar)" \
            "3" "CSV Dosyasindan Toplu Kullanici Ekle" \
            "4" "Rapor, Guvenlik Denetimi, Log ve CSV" \
            "5" "Zamanlanmis Otomatik Rapor (Cron)" \
            "0" "Cikis" \
            3>&1 1>&2 2>&3) || break

        case "$secim" in
            1) tui_kullanici_menusu ;;
            2) tui_grup_menusu ;;
            3) tui_csv_toplu_ekle ;;
            4) tui_rapor_ve_log_menusu ;;
            5) tui_cron_menusu ;;
            0) break ;;
        esac
    done
}
