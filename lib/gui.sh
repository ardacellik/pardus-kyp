#!/usr/bin/env bash
# Pardus Kullanici ve Grup Yonetim Paneli (KYP) - Grafik Arayuz (zenity)

GUI_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if ! declare -f kullanici_ekle >/dev/null 2>&1; then
    # shellcheck source=/dev/null
    source "${GUI_DIZINI}/cekirdek.sh"
fi

GUI_BASLIK="Pardus Kullanici ve Grup Yonetim Paneli (KYP)"

gui_bilgi() {
    local baslik="$1"
    local mesaj="$2"
    zenity --info --title="$GUI_BASLIK - $baslik" --text="$mesaj" --width=440 2>/dev/null || true
}

gui_hata() {
    local baslik="$1"
    local mesaj="$2"
    zenity --error --title="$GUI_BASLIK - $baslik" --text="$mesaj" --width=440 2>/dev/null || true
}

gui_onay() {
    local baslik="$1"
    local soru="$2"
    zenity --question --title="$GUI_BASLIK - $baslik" --text="$soru" --width=440 2>/dev/null
}

gui_kullanici_sec() {
    local baslik="$1"
    local satirlar=()
    local k uid _ _ _ durum

    while IFS='|' read -r k uid _ _ _ durum; do
        [[ -n "$k" ]] && satirlar+=("$k" "$uid" "$durum")
    done < <(kullanicilari_listele)

    if [[ ${#satirlar[@]} -eq 0 ]]; then
        gui_bilgi "Bilgi" "Sistemde listelenecek normal kullanici bulunamadi."
        return 1
    fi

    local secilen
    secilen=$(zenity --list --title="$GUI_BASLIK - $baslik" \
        --text="Islem yapmak istediginiz kullaniciyi secin:" \
        --width=560 --height=380 \
        --column="Kullanici Adi" --column="UID" --column="Durum" \
        "${satirlar[@]}" 2>/dev/null) || return 1

    [[ -z "$secilen" ]] && return 1
    printf '%s' "$secilen"
}

gui_grup_sec() {
    local baslik="$1"
    local satirlar=()
    local g gid uyeler

    while IFS='|' read -r g gid uyeler; do
        [[ -n "$g" ]] && satirlar+=("$g" "$gid" "$uyeler")
    done < <(gruplari_listele)

    if [[ ${#satirlar[@]} -eq 0 ]]; then
        gui_bilgi "Bilgi" "Sistemde listelenecek grup bulunamadi."
        return 1
    fi

    local secilen
    secilen=$(zenity --list --title="$GUI_BASLIK - $baslik" \
        --text="Islem yapmak istediginiz grubu secin:" \
        --width=580 --height=380 \
        --column="Grup Adi" --column="GID" --column="Uyeler" \
        "${satirlar[@]}" 2>/dev/null) || return 1

    [[ -z "$secilen" ]] && return 1
    printf '%s' "$secilen"
}

gui_kullanicilari_goster() {
    local satirlar=()
    local k uid gid ev kabuk durum

    while IFS='|' read -r k uid gid ev kabuk durum; do
        [[ -n "$k" ]] && satirlar+=("$k" "$uid" "$gid" "$ev" "$kabuk" "$durum")
    done < <(kullanicilari_listele)

    zenity --list --title="$GUI_BASLIK - Normal Kullanicilar" \
        --text="Sistemde tanimli normal kullanicilar (UID $MIN_UID - $MAX_UID):" \
        --width=780 --height=420 \
        --column="Kullanici" --column="UID" --column="GID" \
        --column="Ev Dizini" --column="Kabuk" --column="Durum" \
        "${satirlar[@]}" 2>/dev/null || true
}

gui_kullanici_ekle() {
    local k_adi sifre sifre_tekrar ek_grup kabuk cikti

    k_adi=$(zenity --entry --title="$GUI_BASLIK - Yeni Kullanici Ekle" \
        --text="Kullanici adini girin (orn: ahmet_yilmaz):" --width=420 2>/dev/null) || return 0
    [[ -z "$k_adi" ]] && return 0

    sifre=$(zenity --password --title="$GUI_BASLIK - Sifre Belirle ($k_adi)" 2>/dev/null) || return 0
    sifre_tekrar=$(zenity --password --title="$GUI_BASLIK - Sifre Tekrar ($k_adi)" 2>/dev/null) || return 0

    if [[ "$sifre" != "$sifre_tekrar" ]]; then
        gui_hata "Sifre Hatasi" "Girilen sifreler birbiriyle eslesmiyor."
        return 0
    fi

    ek_grup=$(zenity --entry --title="$GUI_BASLIK - Ek Grup (Istege Bagli)" \
        --text="Eklemek istediginiz ikincil grup (bos birakilabilir, orn: sudo):" --width=440 2>/dev/null) || return 0

    kabuk=$(zenity --list --title="$GUI_BASLIK - Giris Kabugu Secimi" \
        --text="'$k_adi' icin varsayilan kabugu secin:" \
        --width=520 --height=300 \
        --column="Kabuk Yolu" --column="Aciklama" \
        "/bin/bash" "Standart Bash Kabugu (Onerilen)" \
        "/bin/sh" "Temel Bourne Kabugu" \
        "/usr/sbin/nologin" "Etkilesimli Giris Kapali (Servis Hesabi)" \
        2>/dev/null) || return 0
    [[ -z "$kabuk" ]] && kabuk="$VARSAYILAN_KABUK"

    if cikti=$(kullanici_ekle "$k_adi" "$sifre" "$ek_grup" "$kabuk" 2>&1); then
        gui_bilgi "Islem Basarili" "$cikti"
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_kullanici_sil() {
    local k_adi ev_sil="hayir" cikti
    k_adi=$(gui_kullanici_sec "Kullanici Sil") || return 0

    if ! gui_onay "Silme Onayi" "'$k_adi' kullanicisini sistemden silmek istediginize emin misiniz?"; then
        return 0
    fi

    if gui_onay "Ev Dizini" "'$k_adi' kullanicisina ait /home/$k_adi dizini de kalici olarak silinsin mi?"; then
        ev_sil="evet"
    fi

    if cikti=$(kullanici_sil "$k_adi" "$ev_sil" 2>&1); then
        gui_bilgi "Islem Basarili" "$cikti"
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_sifre_degistir() {
    local k_adi yeni_sifre tekrar cikti
    k_adi=$(gui_kullanici_sec "Kullanici Sifresi Degistir") || return 0

    yeni_sifre=$(zenity --password --title="$GUI_BASLIK - Yeni Sifre ($k_adi)" 2>/dev/null) || return 0
    tekrar=$(zenity --password --title="$GUI_BASLIK - Yeni Sifre Tekrar ($k_adi)" 2>/dev/null) || return 0

    if [[ "$yeni_sifre" != "$tekrar" ]]; then
        gui_hata "Sifre Hatasi" "Girilen sifreler eslesmiyor."
        return 0
    fi

    if cikti=$(kullanici_sifre_degistir "$k_adi" "$yeni_sifre" 2>&1); then
        gui_bilgi "Islem Basarili" "$cikti"
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_durum_degistir() {
    local k_adi secim cikti
    k_adi=$(gui_kullanici_sec "Hesap Kilitle / Kilit Ac") || return 0

    secim=$(zenity --list --title="$GUI_BASLIK - Hesap Durumu ($k_adi)" \
        --text="Uygulamak istediginiz islemi secin:" \
        --width=520 --height=260 \
        --column="Islem" --column="Aciklama" \
        "kilitle" "Kullanici hesabini kilitle (oturum acmayi engelle)" \
        "ac" "Kullanici hesap kilidini kaldir" \
        2>/dev/null) || return 0
    [[ -z "$secim" ]] && return 0

    if cikti=$(kullanici_durum_degistir "$k_adi" "$secim" 2>&1); then
        gui_bilgi "Islem Basarili" "'$k_adi' hesabi icin '$secim' islemi tamamlandi."
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_kabuk_degistir() {
    local k_adi yeni_kabuk cikti
    k_adi=$(gui_kullanici_sec "Kullanici Kabugu Degistir") || return 0

    yeni_kabuk=$(zenity --list --title="$GUI_BASLIK - Kabuk Secimi ($k_adi)" \
        --text="Yeni giris kabugunu secin:" \
        --width=520 --height=280 \
        --column="Kabuk Yolu" --column="Aciklama" \
        "/bin/bash" "Standart Bash Kabugu" \
        "/bin/sh" "Bourne Kabugu" \
        "/usr/sbin/nologin" "Giris Kapali (nologin)" \
        2>/dev/null) || return 0
    [[ -z "$yeni_kabuk" ]] && return 0

    if cikti=$(kullanici_kabuk_degistir "$k_adi" "$yeni_kabuk" 2>&1); then
        gui_bilgi "Islem Basarili" "$cikti"
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_kullanici_detay() {
    local k_adi cikti gecici
    k_adi=$(gui_kullanici_sec "Kullanici Detayi") || return 0

    if ! cikti=$(kullanici_detay_getir "$k_adi" 2>&1); then
        gui_hata "Kullanici Detayi" "$cikti"
        return 0
    fi

    gecici="$(mktemp /tmp/kyp_gui_detay.XXXXXX)"
    printf '%s\n' "$cikti" > "$gecici"
    zenity --text-info --title="$GUI_BASLIK - Kullanici Detayi ($k_adi)" \
        --filename="$gecici" --width=700 --height=360 2>/dev/null || true
    rm -f "$gecici"
}

gui_kullanici_menusu() {
    while true; do
        local secim
        secim=$(zenity --list --title="$GUI_BASLIK - Kullanici Yonetimi" \
            --text="Bir kullanici islemi secin:" \
            --width=580 --height=420 \
            --column="Kod" --column="Islem" \
            "1" "Sistemdeki Kullanicilari Listele" \
            "2" "Yeni Kullanici Ekle" \
            "3" "Kullanici Sil" \
            "4" "Kullanici Sifresi Degistir" \
            "5" "Hesap Kilitle / Kilidi Ac" \
            "6" "Kullanici Giris Kabugunu Degistir" \
            "7" "Kullanici Detayini Goruntule" \
            "0" "Ana Menuye Don" \
            2>/dev/null) || break

        case "$secim" in
            1) gui_kullanicilari_goster ;;
            2) gui_kullanici_ekle ;;
            3) gui_kullanici_sil ;;
            4) gui_sifre_degistir ;;
            5) gui_durum_degistir ;;
            6) gui_kabuk_degistir ;;
            7) gui_kullanici_detay ;;
            0|"") break ;;
        esac
    done
}

gui_gruplari_goster() {
    local satirlar=()
    local g gid uyeler

    while IFS='|' read -r g gid uyeler; do
        [[ -n "$g" ]] && satirlar+=("$g" "$gid" "$uyeler")
    done < <(gruplari_listele)

    zenity --list --title="$GUI_BASLIK - Sistem ve Ozel Gruplar" \
        --text="Sistemde tanimli gruplar ve uyeleri:" \
        --width=660 --height=400 \
        --column="Grup Adi" --column="GID" --column="Uyeler" \
        "${satirlar[@]}" 2>/dev/null || true
}

gui_grup_olustur() {
    local g_adi cikti
    g_adi=$(zenity --entry --title="$GUI_BASLIK - Yeni Grup Olustur" \
        --text="Olusturulacak grup adini girin (orn: gelistiriciler):" --width=420 2>/dev/null) || return 0
    [[ -z "$g_adi" ]] && return 0

    if cikti=$(grup_olustur "$g_adi" 2>&1); then
        gui_bilgi "Islem Basarili" "$cikti"
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_grup_sil() {
    local g_adi cikti
    g_adi=$(gui_grup_sec "Grup Sil") || return 0

    if ! gui_onay "Grup Silme Onayi" "'$g_adi' grubunu silmek istediginize emin misiniz?"; then
        return 0
    fi

    if cikti=$(grup_sil "$g_adi" 2>&1); then
        gui_bilgi "Islem Basarili" "$cikti"
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_kullanici_gruba_ekle() {
    local k_adi g_adi cikti
    k_adi=$(gui_kullanici_sec "Gruba Eklenecek Kullanici") || return 0
    g_adi=$(gui_grup_sec "Hedef Grup Secimi") || return 0

    if cikti=$(kullanici_gruba_ekle "$k_adi" "$g_adi" 2>&1); then
        gui_bilgi "Islem Basarili" "$cikti"
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_kullanici_gruptan_cikar() {
    local k_adi g_adi cikti
    k_adi=$(gui_kullanici_sec "Gruptan Cikarilacak Kullanici") || return 0
    g_adi=$(gui_grup_sec "Cikarilacak Grup Secimi") || return 0

    if cikti=$(kullanici_gruptan_cikar "$k_adi" "$g_adi" 2>&1); then
        gui_bilgi "Islem Basarili" "$cikti"
    else
        gui_hata "Islem Basarisiz" "$cikti"
    fi
}

gui_grup_menusu() {
    while true; do
        local secim
        secim=$(zenity --list --title="$GUI_BASLIK - Grup Yonetimi" \
            --text="Bir grup islemi secin:" \
            --width=560 --height=360 \
            --column="Kod" --column="Islem" \
            "1" "Gruplari ve Uyelerini Listele" \
            "2" "Yeni Grup Olustur" \
            "3" "Grup Sil" \
            "4" "Kullaniciyi Gruba Ekle" \
            "5" "Kullaniciyi Gruptan Cikar" \
            "0" "Ana Menuye Don" \
            2>/dev/null) || break

        case "$secim" in
            1) gui_gruplari_goster ;;
            2) gui_grup_olustur ;;
            3) gui_grup_sil ;;
            4) gui_kullanici_gruba_ekle ;;
            5) gui_kullanici_gruptan_cikar ;;
            0|"") break ;;
        esac
    done
}

gui_csv_toplu_ekle() {
    local csv_yolu cikti
    csv_yolu=$(zenity --file-selection --title="$GUI_BASLIK - CSV Dosyasi Secin" \
        --filename="${PROJE_DIZINI}/ornek_kullanicilar.csv" \
        --file-filter="CSV Dosyalari (*.csv) | *.csv" \
        --file-filter="Tum Dosyalar | *" 2>/dev/null) || return 0
    [[ -z "$csv_yolu" ]] && return 0

    if ! gui_onay "Toplu Aktarim Onayi" "Secilen dosyadaki kullanicilar sisteme eklenecek:\n$csv_yolu\n\nDevam edilsin mi?"; then
        return 0
    fi

    if cikti=$(csv_toplu_kullanici_ekle "$csv_yolu" 2>&1); then
        gui_bilgi "Toplu Aktarim Sonucu" "$cikti"
    else
        gui_hata "Toplu Aktarim Hatasi" "$cikti"
    fi
}

gui_rapor_ve_log_menusu() {
    while true; do
        local secim
        secim=$(zenity --list --title="$GUI_BASLIK - Raporlama, Guvenlik ve Loglar" \
            --text="Bir islem secin:" \
            --width=600 --height=380 \
            --column="Kod" --column="Islem" \
            "1" "Anlik Sistem Raporu Olustur ve Goruntule" \
            "2" "Denetim Loglarini Goruntule" \
            "3" "Guvenlik ve Yetki Denetimi" \
            "4" "Log Ozetini Goruntule" \
            "5" "Kullanici Listesini CSV Disa Aktar" \
            "0" "Ana Menuye Don" \
            2>/dev/null) || break

        case "$secim" in
            1)
                local rapor_yolu
                rapor_yolu="$(sistem_raporu_olustur)"
                zenity --text-info --title="$GUI_BASLIK - Sistem Raporu ($rapor_yolu)" \
                    --filename="$rapor_yolu" --width=820 --height=540 2>/dev/null || true
                ;;
            2)
                local aktif_log="$LOG_DOSYASI"
                [[ ! -f "$aktif_log" && -f "/tmp/pardus-kyp.log" ]] && aktif_log="/tmp/pardus-kyp.log"
                if [[ -f "$aktif_log" ]]; then
                    zenity --text-info --title="$GUI_BASLIK - Islem Loglari ($aktif_log)" \
                        --filename="$aktif_log" --width=800 --height=500 2>/dev/null || true
                else
                    gui_bilgi "Bilgi" "Henuz kaydedilmis bir log dosyasi bulunmuyor."
                fi
                ;;
            3)
                local denetim_gecici
                denetim_gecici="$(mktemp /tmp/kyp_gui_denetim.XXXXXX)"
                guvenlik_denetimi > "$denetim_gecici" 2>&1
                zenity --text-info --title="$GUI_BASLIK - Guvenlik ve Yetki Denetimi" \
                    --filename="$denetim_gecici" --width=700 --height=420 2>/dev/null || true
                rm -f "$denetim_gecici"
                ;;
            4)
                local ozet_gecici
                ozet_gecici="$(mktemp /tmp/kyp_gui_log_ozet.XXXXXX)"
                log_ozeti_getir > "$ozet_gecici" 2>&1
                zenity --text-info --title="$GUI_BASLIK - Log Ozeti" \
                    --filename="$ozet_gecici" --width=780 --height=360 2>/dev/null || true
                rm -f "$ozet_gecici"
                ;;
            5)
                local varsayilan_csv hedef_csv csv_cikti
                mkdir -p "${RAPOR_DIZINI:-/var/log/pardus-kyp-raporlar}" 2>/dev/null || true
                varsayilan_csv="${RAPOR_DIZINI:-/var/log/pardus-kyp-raporlar}/kullanicilar_$(date '+%Y%m%d_%H%M%S').csv"
                hedef_csv=$(zenity --entry --title="$GUI_BASLIK - CSV Disa Aktar" \
                    --text="CSV dosyasinin kaydedilecegi tam yolu girin:" \
                    --entry-text="$varsayilan_csv" --width=560 2>/dev/null) || continue
                [[ -z "$hedef_csv" ]] && continue
                if csv_cikti=$(kullanicilari_csv_disa_aktar "$hedef_csv" 2>&1); then
                    gui_bilgi "CSV Disa Aktarim" "Kullanici listesi CSV olarak disa aktarildi:\n$csv_cikti"
                else
                    gui_hata "CSV Disa Aktarim Hatasi" "$csv_cikti"
                fi
                ;;
            0|"") break ;;
        esac
    done
}

gui_cron_menusu() {
    while true; do
        local secim durum
        durum="$(cron_durumu_getir)"

        secim=$(zenity --list --title="$GUI_BASLIK - Otomatik Rapor Zamanlayici" \
            --text="Mevcut Durum: $durum\n\nBir zamanlama islemi secin:" \
            --width=640 --height=360 \
            --column="Kod" --column="Zamanlama Secenegi" \
            "1" "Her Gun Saat 08:00 Icin Zamanla (0 8 * * *)" \
            "2" "Her Saat Basi Icin Zamanla (0 * * * *)" \
            "3" "Her Pazartesi Saat 09:00 Icin Zamanla (0 9 * * 1)" \
            "4" "Ozel Cron Zaman Ifadesi Gir" \
            "5" "Zamanlanmis Rapor Gorevini Kaldir" \
            "0" "Ana Menuye Don" \
            2>/dev/null) || break

        local cikti=""
        case "$secim" in
            1) cikti=$(cron_gorevi_ayarla "0 8 * * *" 2>&1) || true ;;
            2) cikti=$(cron_gorevi_ayarla "0 * * * *" 2>&1) || true ;;
            3) cikti=$(cron_gorevi_ayarla "0 9 * * 1" 2>&1) || true ;;
            4)
                local ozel_cron
                ozel_cron=$(zenity --entry --title="$GUI_BASLIK - Ozel Cron Ifadesi" \
                    --text="Cron zaman formatini girin (dk saat gun ay haftanin_gunu):" \
                    --entry-text="30 18 * * 5" --width=480 2>/dev/null) || continue
                [[ -z "$ozel_cron" ]] && continue
                cikti=$(cron_gorevi_ayarla "$ozel_cron" 2>&1) || true
                ;;
            5) cikti=$(cron_gorevi_kaldir 2>&1) || true ;;
            0|"") break ;;
        esac

        [[ -n "$cikti" ]] && gui_bilgi "Cron Zamanlayici" "$cikti"
    done
}

gui_ana_menu() {
    while true; do
        local secim
        secim=$(zenity --list --title="$GUI_BASLIK - Ana Menu" \
            --text="Yonetim panelinden bir modul secin:" \
            --width=620 --height=380 \
            --column="Kod" --column="Modul" \
            "1" "Kullanici Yonetimi (Ekle, Sil, Sifre, Kilit, Kabuk)" \
            "2" "Grup Yonetimi (Olustur, Sil, Uye Ekle/Cikar)" \
            "3" "CSV Dosyasindan Toplu Kullanici Ekle" \
            "4" "Sistem Raporu ve Denetim Loglari" \
            "5" "Zamanlanmis Otomatik Rapor (Cron)" \
            "0" "Cikis" \
            2>/dev/null) || break

        case "$secim" in
            1) gui_kullanici_menusu ;;
            2) gui_grup_menusu ;;
            3) gui_csv_toplu_ekle ;;
            4) gui_rapor_ve_log_menusu ;;
            5) gui_cron_menusu ;;
            0|"") break ;;
        esac
    done
}
