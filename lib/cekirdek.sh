#!/usr/bin/env bash
# Pardus Kullanici ve Grup Yonetim Paneli (KYP) - Cekirdek Kutuphane

PROJE_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AYAR_DOSYASI="${PROJE_DIZINI}/ayarlar.conf"

ayarlari_yukle() {
    if [[ -f "$AYAR_DOSYASI" ]]; then
        # shellcheck source=/dev/null
        source "$AYAR_DOSYASI"
    fi

    : "${VARSAYILAN_KABUK:=/bin/bash}"
    : "${MIN_UID:=1000}"
    : "${MAX_UID:=60000}"
    : "${LOG_DOSYASI:=/var/log/pardus-kyp.log}"
    : "${RAPOR_DIZINI:=/var/log/pardus-kyp-raporlar}"
    : "${CSV_AYIRICI:=,}"
    : "${VARSAYILAN_CRON:=0 8 * * *}"
}

ayarlari_yukle

log_yaz() {
    local seviye="$1"
    local mesaj="$2"
    local tarih
    local aktif_kullanici
    tarih="$(date '+%Y-%m-%d %H:%M:%S')"
    aktif_kullanici="${SUDO_USER:-${USER:-${LOGNAME:-root}}}"

    local log_klasoru
    log_klasoru="$(dirname "$LOG_DOSYASI")"
    if [[ ! -d "$log_klasoru" ]]; then
        mkdir -p "$log_klasoru" 2>/dev/null || true
    fi

    if ! printf '[%s] [%s] [%s] %s\n' "$tarih" "$seviye" "$aktif_kullanici" "$mesaj" >> "$LOG_DOSYASI" 2>/dev/null; then
        printf '[%s] [%s] [%s] %s\n' "$tarih" "$seviye" "$aktif_kullanici" "$mesaj" >> "/tmp/pardus-kyp.log"
    fi
}

root_kontrol() {
    if [[ "$EUID" -ne 0 ]]; then
        echo "HATA: Bu islem icin yonetici (sudo/root) yetkisi gereklidir." >&2
        return 1
    fi
    return 0
}

kullanici_adi_gecerli_mi() {
    local ad="$1"
    local LC_ALL=C
    [[ "$ad" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]
}

grup_adi_gecerli_mi() {
    local ad="$1"
    local LC_ALL=C
    [[ "$ad" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]
}

kullanicilari_listele() {
    while IFS=: read -r k_adi _ uid gid _ ev kabuk; do
        if [[ "$uid" -ge "$MIN_UID" && "$uid" -le "$MAX_UID" && "$k_adi" != "nobody" ]]; then
            local durum_kod
            local durum_metin="Aktif"
            durum_kod="$(passwd -S "$k_adi" 2>/dev/null | awk '{print $2}')"
            if [[ "$durum_kod" == "L" ]]; then
                durum_metin="Kilitli"
            elif [[ "$durum_kod" == "NP" ]]; then
                durum_metin="Sifresiz"
            fi
            printf '%s|%s|%s|%s|%s|%s\n' "$k_adi" "$uid" "$gid" "$ev" "$kabuk" "$durum_metin"
        fi
    done < /etc/passwd
}

kullanici_ekle() {
    local k_adi="$1"
    local sifre="$2"
    local ek_grup="${3:-}"
    local kabuk="${4:-$VARSAYILAN_KABUK}"

    root_kontrol || return 1

    if ! kullanici_adi_gecerli_mi "$k_adi"; then
        echo "HATA: Gecersiz kullanici adi formati ($k_adi)." >&2
        log_yaz "HATA" "Gecersiz kullanici adi denemesi: $k_adi"
        return 1
    fi

    if id "$k_adi" &>/dev/null; then
        echo "HATA: '$k_adi' kullanicisi sistemde zaten mevcut." >&2
        log_yaz "UYARI" "Mevcut kullanici ekleme denemesi: $k_adi"
        return 1
    fi

    if [[ -z "$sifre" || ${#sifre} -lt "${MIN_SIFRE_UZUNLUGU:-6}" ]]; then
        echo "HATA: Sifre en az ${MIN_SIFRE_UZUNLUGU:-6} karakter olmalidir." >&2
        return 1
    fi

    local useradd_param=(-m -s "$kabuk")
    if [[ -n "$ek_grup" ]]; then
        if ! grup_adi_gecerli_mi "$ek_grup"; then
            echo "HATA: Gecersiz grup adi ($ek_grup)." >&2
            return 1
        fi
        if ! getent group "$ek_grup" &>/dev/null; then
            groupadd "$ek_grup" || return 1
            log_yaz "BILGI" "Yeni grup otomatik olusturuldu: $ek_grup"
        fi
        useradd_param+=(-G "$ek_grup")
    fi

    if ! useradd "${useradd_param[@]}" "$k_adi"; then
        echo "HATA: '$k_adi' kullanicisi olusturulamadi." >&2
        log_yaz "HATA" "useradd basarisiz oldu: $k_adi"
        return 1
    fi

    if ! printf '%s:%s\n' "$k_adi" "$sifre" | chpasswd; then
        userdel -r "$k_adi" &>/dev/null || true
        echo "HATA: Kullanici sifresi atanamadi, islem geri alindi." >&2
        log_yaz "HATA" "chpasswd basarisiz oldu: $k_adi"
        return 1
    fi

    log_yaz "BASARILI" "Kullanici olusturuldu: $k_adi (Kabuk: $kabuk, Ek Grup: ${ek_grup:-Yok})"
    echo "BASARILI: '$k_adi' kullanicisi olusturuldu."
    return 0
}

kullanici_sil() {
    local k_adi="$1"
    local ev_sil="${2:-evet}"

    root_kontrol || return 1

    if [[ "$k_adi" == "root" || "$k_adi" == "${SUDO_USER:-}" ]]; then
        echo "HATA: Sistem veya aktif oturum kullanicisi silinemez ($k_adi)." >&2
        log_yaz "KRITIK" "Korunan kullaniciyi silme girisimi engellendi: $k_adi"
        return 1
    fi

    if ! id "$k_adi" &>/dev/null; then
        echo "HATA: '$k_adi' kullanicisi bulunamadi." >&2
        return 1
    fi

    local k_uid
    k_uid="$(id -u "$k_adi")"
    if [[ "$k_uid" -lt "${MIN_UID:-1000}" || "$k_uid" -gt "${MAX_UID:-60000}" ]]; then
        echo "HATA: Sistem kullanicisi silinemez ($k_adi, UID: $k_uid)." >&2
        log_yaz "KRITIK" "Sistem kullanicisini silme girisimi engellendi: $k_adi (UID: $k_uid)"
        return 1
    fi

    if [[ "$ev_sil" == "evet" ]]; then
        userdel -r "$k_adi" &>/dev/null || userdel "$k_adi" &>/dev/null
    else
        userdel "$k_adi" &>/dev/null
    fi

    if id "$k_adi" &>/dev/null; then
        echo "HATA: '$k_adi' kullanicisi silinemedi (aktif islemleri olabilir)." >&2
        log_yaz "HATA" "Kullanici silinemedi: $k_adi"
        return 1
    fi

    log_yaz "BASARILI" "Kullanici silindi: $k_adi (Ev dizini silindi: $ev_sil)"
    echo "BASARILI: '$k_adi' kullanicisi sistemden silindi."
    return 0
}

kullanici_sifre_degistir() {
    local k_adi="$1"
    local yeni_sifre="$2"

    root_kontrol || return 1

    if ! id "$k_adi" &>/dev/null; then
        echo "HATA: '$k_adi' kullanicisi bulunamadi." >&2
        return 1
    fi

    if [[ -z "$yeni_sifre" || ${#yeni_sifre} -lt "${MIN_SIFRE_UZUNLUGU:-6}" ]]; then
        echo "HATA: Yeni sifre en az ${MIN_SIFRE_UZUNLUGU:-6} karakter olmalidir." >&2
        return 1
    fi

    if printf '%s:%s\n' "$k_adi" "$yeni_sifre" | chpasswd; then
        log_yaz "BASARILI" "Kullanici sifresi guncellendi: $k_adi"
        echo "BASARILI: '$k_adi' sifresi degistirildi."
        return 0
    fi

    echo "HATA: Sifre guncellenemedi." >&2
    return 1
}

kullanici_durum_degistir() {
    local k_adi="$1"
    local islem="$2" # kilitle veya ac

    root_kontrol || return 1

    if ! id "$k_adi" &>/dev/null; then
        echo "HATA: '$k_adi' kullanicisi bulunamadi." >&2
        return 1
    fi

    if [[ "$islem" == "kilitle" ]]; then
        if [[ "$k_adi" == "root" || "$k_adi" == "${SUDO_USER:-}" ]]; then
            echo "HATA: Aktif yonetici hesabi kilitlenemez." >&2
            return 1
        fi
        usermod -L "$k_adi" && log_yaz "BASARILI" "Kullanici hesabi kilitlendi: $k_adi"
    elif [[ "$islem" == "ac" ]]; then
        usermod -U "$k_adi" && log_yaz "BASARILI" "Kullanici hesap kilidi acildi: $k_adi"
    else
        echo "HATA: Gecersiz islem ($islem)." >&2
        return 1
    fi
}

kullanici_kabuk_degistir() {
    local k_adi="$1"
    local yeni_kabuk="$2"

    root_kontrol || return 1

    if ! id "$k_adi" &>/dev/null; then
        echo "HATA: '$k_adi' kullanicisi bulunamadi." >&2
        return 1
    fi

    if [[ ! -x "$yeni_kabuk" ]]; then
        echo "HATA: Gecersiz veya calistirilabilir olmayan kabuk yolu ($yeni_kabuk)." >&2
        return 1
    fi

    if usermod -s "$yeni_kabuk" "$k_adi"; then
        log_yaz "BASARILI" "Kullanici kabugu guncellendi: $k_adi -> $yeni_kabuk"
        echo "BASARILI: '$k_adi' kabugu '$yeni_kabuk' olarak ayarlandi."
        return 0
    fi

    return 1
}

gruplari_listele() {
    local g_adi _ gid uyeler
    while IFS=: read -r g_adi _ gid uyeler; do
        if { [[ "$gid" -ge "$MIN_UID" && "$gid" -le "$MAX_UID" ]] || [[ "$g_adi" == "sudo" || "$g_adi" == "users" ]]; } && [[ "$g_adi" != "nogroup" ]]; then
            printf '%s|%s|%s\n' "$g_adi" "$gid" "${uyeler:-Yok}"
        fi
    done < /etc/group
}

grup_olustur() {
    local g_adi="$1"

    root_kontrol || return 1

    if ! grup_adi_gecerli_mi "$g_adi"; then
        echo "HATA: Gecersiz grup adi formati ($g_adi)." >&2
        return 1
    fi

    if getent group "$g_adi" &>/dev/null; then
        echo "HATA: '$g_adi' grubu zaten mevcut." >&2
        return 1
    fi

    if groupadd "$g_adi"; then
        log_yaz "BASARILI" "Yeni grup olusturuldu: $g_adi"
        echo "BASARILI: '$g_adi' grubu olusturuldu."
        return 0
    fi

    echo "HATA: '$g_adi' grubu olusturulamadi." >&2
    return 1
}

grup_sil() {
    local g_adi="$1"

    root_kontrol || return 1

    if [[ "$g_adi" == "root" || "$g_adi" == "sudo" || "$g_adi" == "users" ]]; then
        echo "HATA: Sistem grubu silinemez ($g_adi)." >&2
        log_yaz "KRITIK" "Sistem grubunu silme girisimi engellendi: $g_adi"
        return 1
    fi

    if ! getent group "$g_adi" &>/dev/null; then
        echo "HATA: '$g_adi' grubu bulunamadi." >&2
        return 1
    fi

    if groupdel "$g_adi" 2>/dev/null; then
        log_yaz "BASARILI" "Grup silindi: $g_adi"
        echo "BASARILI: '$g_adi' grubu silindi."
        return 0
    fi

    echo "HATA: '$g_adi' grubu silinemedi (bir kullanicinin birincil grubu olabilir)." >&2
    return 1
}

kullanici_gruba_ekle() {
    local k_adi="$1"
    local g_adi="$2"

    root_kontrol || return 1

    if ! id "$k_adi" &>/dev/null; then
        echo "HATA: '$k_adi' kullanicisi bulunamadi." >&2
        return 1
    fi

    if ! getent group "$g_adi" &>/dev/null; then
        echo "HATA: '$g_adi' grubu bulunamadi." >&2
        return 1
    fi

    if usermod -aG "$g_adi" "$k_adi"; then
        log_yaz "BASARILI" "Kullanici gruba eklendi: $k_adi -> $g_adi"
        echo "BASARILI: '$k_adi' kullanicisi '$g_adi' grubuna eklendi."
        return 0
    fi

    return 1
}

kullanici_gruptan_cikar() {
    local k_adi="$1"
    local g_adi="$2"

    root_kontrol || return 1

    if ! id "$k_adi" &>/dev/null; then
        echo "HATA: '$k_adi' kullanicisi bulunamadi." >&2
        return 1
    fi

    if ! getent group "$g_adi" &>/dev/null; then
        echo "HATA: '$g_adi' grubu bulunamadi." >&2
        return 1
    fi

    if gpasswd -d "$k_adi" "$g_adi" &>/dev/null; then
        log_yaz "BASARILI" "Kullanici gruptan cikarildi: $k_adi <- $g_adi"
        echo "BASARILI: '$k_adi' kullanicisi '$g_adi' grubundan cikarildi."
        return 0
    fi

    echo "HATA: '$k_adi' kullanicisi '$g_adi' grubundan cikarilamadi." >&2
    return 1
}

csv_toplu_kullanici_ekle() {
    local csv_dosyasi="$1"

    root_kontrol || return 1

    if [[ ! -f "$csv_dosyasi" ]]; then
        echo "HATA: CSV dosyasi bulunamadi ($csv_dosyasi)." >&2
        return 1
    fi

    local basarili=0
    local hatali=0
    local satir_no=0
    local k_adi sifre ek_grup kabuk

    while IFS="$CSV_AYIRICI" read -r k_adi sifre ek_grup kabuk || [[ -n "$k_adi" ]]; do
        satir_no=$((satir_no + 1))
        k_adi="${k_adi//$'\r'/}"
        sifre="${sifre//$'\r'/}"
        ek_grup="${ek_grup//$'\r'/}"
        kabuk="${kabuk//$'\r'/}"

        [[ -z "$k_adi" || "$k_adi" == "kullanici_adi" || "$k_adi" =~ ^# ]] && continue

        if kullanici_ekle "$k_adi" "$sifre" "$ek_grup" "${kabuk:-$VARSAYILAN_KABUK}" >/dev/null 2>&1; then
            basarili=$((basarili + 1))
        else
            hatali=$((hatali + 1))
            log_yaz "UYARI" "CSV satir $satir_no atlandi: $k_adi"
        fi
    done < "$csv_dosyasi"

    log_yaz "BILGI" "CSV toplu aktarim tamamlandi ($csv_dosyasi): $basarili basarili, $hatali hatali"
    printf 'Toplu islem tamamlandi -> Basarili: %d | Hatali/Atlanan: %d\n' "$basarili" "$hatali"
}

sistem_raporu_olustur() {
    local hedef_dosya="${1:-}"
    local tarih
    tarih="$(date '+%Y-%m-%d %H:%M:%S')"

    if [[ -z "$hedef_dosya" ]]; then
        mkdir -p "$RAPOR_DIZINI" 2>/dev/null || RAPOR_DIZINI="/tmp/pardus-kyp-raporlar"
        mkdir -p "$RAPOR_DIZINI"
        hedef_dosya="${RAPOR_DIZINI}/rapor_$(date '+%Y%m%d_%H%M%S').txt"
    fi

    {
        echo "============================================================"
        echo "PARDUS KULLANICI VE GRUP YONETIM PANELI - SISTEM RAPORU"
        echo "Olusturulma Tarihi : $tarih"
        echo "Sunucu / Makine    : $(hostname)"
        echo "============================================================"
        echo ""
        echo "[1] NORMAL KULLANICILAR (UID $MIN_UID - $MAX_UID)"
        printf '%-18s %-8s %-8s %-22s %-15s %-10s\n' "KULLANICI" "UID" "GID" "EV DIZINI" "KABUK" "DURUM"
        echo "--------------------------------------------------------------------------------"
        kullanicilari_listele | while IFS='|' read -r k uid gid ev kabuk durum; do
            printf '%-18s %-8s %-8s %-22s %-15s %-10s\n' "$k" "$uid" "$gid" "$ev" "$kabuk" "$durum"
        done
        echo ""
        echo "[2] SISTEM VE OZEL GRUPLAR"
        printf '%-20s %-8s %s\n' "GRUP ADI" "GID" "UYELER"
        echo "--------------------------------------------------------------------------------"
        gruplari_listele | while IFS='|' read -r g gid uyeler; do
            printf '%-20s %-8s %s\n' "$g" "$gid" "$uyeler"
        done
        echo ""
        echo "[3] OTURUM ACABILEN KULLANICILAR"
        oturum_acan_kullanicilari_listele | awk '{say++; print} END {if (!say) print "Oturum acabilen kullanici bulunamadi."}'
        echo ""
        echo "[4] KILITLI HESAPLAR"
        kullanicilari_listele | awk -F'|' '$6 == "Kilitli" {say++; print $1} END {if (!say) print "Kilitli hesap bulunmuyor."}'
        echo ""
        echo "[5] SUDO YETKILI KULLANICILAR"
        getent group sudo || echo "Sudo grubu okunamadi."
        echo ""
        echo "[6] SON 10 ISLEM LOGU"
        if [[ -f "$LOG_DOSYASI" ]]; then
            tail -n 10 "$LOG_DOSYASI"
        elif [[ -f "/tmp/pardus-kyp.log" ]]; then
            tail -n 10 "/tmp/pardus-kyp.log"
        else
            echo "Henuz log kaydi bulunmuyor."
        fi
    } > "$hedef_dosya"

    log_yaz "BILGI" "Sistem raporu olusturuldu: $hedef_dosya"
    echo "$hedef_dosya"
}

cron_gorevi_ayarla() {
    local zaman_ifadesi="${1:-$VARSAYILAN_CRON}"
    local betik_yolu="${PROJE_DIZINI}/pardus-kyp.sh"
    local etiket="# PARDUS-KYP-OTOMATIK-RAPOR"

    root_kontrol || return 1

    local mevcut_cron
    mevcut_cron="$(crontab -l 2>/dev/null | grep -v "$etiket" || true)"

    {
        [[ -n "$mevcut_cron" ]] && printf '%s\n' "$mevcut_cron"
        printf '%s %s --otomatik-rapor %s\n' "$zaman_ifadesi" "$betik_yolu" "$etiket"
    } | crontab -

    log_yaz "BASARILI" "Cron zamanlanmis rapor gorevi ayarlandi: $zaman_ifadesi"
    echo "BASARILI: Zamanlanmis rapor gorevi kaydedildi ($zaman_ifadesi)."
}

cron_gorevi_kaldir() {
    local etiket="# PARDUS-KYP-OTOMATIK-RAPOR"

    root_kontrol || return 1

    local mevcut_cron
    mevcut_cron="$(crontab -l 2>/dev/null | grep -v "$etiket" || true)"
    printf '%s\n' "$mevcut_cron" | crontab -

    log_yaz "BILGI" "Cron zamanlanmis rapor gorevi kaldirildi."
    echo "BASARILI: Zamanlanmis rapor gorevi kaldirildi."
}

cron_durumu_getir() {
    local etiket="# PARDUS-KYP-OTOMATIK-RAPOR"
    local kayit
    kayit="$(crontab -l 2>/dev/null | grep "$etiket" || true)"
    if [[ -n "$kayit" ]]; then
        echo "Aktif: $kayit"
    else
        echo "Pasif (Tanimli zamanlanmis gorev yok)"
    fi
}

bagimlilik_kontrol() {
    local eksik=0 arac
    local ZORUNLU_ARACLAR=("whiptail" "zenity" "crontab" "awk" "getent")
    for arac in "${ZORUNLU_ARACLAR[@]}"; do
        command -v "$arac" >/dev/null 2>&1 || { echo "HATA: Eksik paket: $arac" >&2; eksik=1; }
    done
    return "$eksik"
}

oturum_acan_kullanicilari_listele() {
    getent passwd | awk -F: -v min="${MIN_UID:-1000}" -v max="${MAX_UID:-60000}" '$3 >= min && $3 <= max && $7 !~ /(nologin|false)$/ {print $1}' | sort
}

komut_hata_logla() {
    printf '[%s] [HATA] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" 2>> "$LOG_DOSYASI" >> "$LOG_DOSYASI"
}

sifre_uzunluk_kontrol() {
    local sifre="$1" min="${MIN_SIFRE_UZUNLUGU:-6}"
    if [[ "${#sifre}" -lt "$min" ]]; then
        echo "HATA: Sifre en az $min karakter olmalidir." >&2
        return 1
    fi
    return 0
}

kullanici_detay_getir() {
    local kullanici="$1"
    if ! id "$kullanici" >/dev/null 2>&1; then
        echo "HATA: Kullanici bulunamadi: $kullanici" >&2
        return 1
    fi
    printf "=== Kullanici Kimlik ve Grup Bilgisi ===\n"
    id "$kullanici"
    printf "=== Hesap ve Parola Durumu ===\n"
    passwd -S "$kullanici" 2>/dev/null || getent passwd "$kullanici"
}

guvenlik_denetimi() {
    printf "=== Pardus-KYP Guvenlik ve Yetki Denetimi ===\n"
    printf "1) Root (UID 0) Yetkili Hesaplar:\n"
    awk -F: '$3 == 0 {print "   - " $1}' /etc/passwd
    printf "2) Sudo Grubu Uyeleri:\n"
    getent group sudo | awk -F: '{print "   - " ($4 == "" ? "Yok" : $4)}'
    printf "3) Kilitli Hesaplar:\n"
    passwd -Sa 2>/dev/null | awk '$2 == "L" {print "   - " $1}' || true
}

log_ozeti_getir() {
    local log_dosyasi="${LOG_DOSYASI:-/var/log/pardus-kyp.log}"
    if [[ ! -f "$log_dosyasi" ]]; then
        echo "Henuz log kaydi bulunmuyor."
        return 0
    fi
    local toplam hata
    toplam=$(wc -l < "$log_dosyasi")
    hata=$(grep -c "\[HATA\]" "$log_dosyasi" || true)
    printf "Toplam Log Satiri: %s | Hata Kaydi: %s\n" "$toplam" "$hata"
    tail -n 5 "$log_dosyasi"
}

kullanicilari_csv_disa_aktar() {
    local zaman hedef_dosya sep
    zaman="$(date '+%Y%m%d_%H%M%S')"
    hedef_dosya="${1:-${RAPOR_DIZINI:-/var/log/pardus-kyp-raporlar}/kullanicilar_${zaman}.csv}"
    sep="${CSV_AYIRICI:-,}"
    mkdir -p "$(dirname "$hedef_dosya")"
    printf 'kullanici_adi%suid%sgid%saciklama%sev_dizini%skabuk\n' "$sep" "$sep" "$sep" "$sep" "$sep" > "$hedef_dosya"
    awk -F: -v min="${MIN_UID:-1000}" -v max="${MAX_UID:-60000}" -v sep="$sep" '$3 >= min && $3 <= max {g=$5; gsub(/"/, "\"\"", g); printf "%s%s%s%s%s%s\"%s\"%s%s%s%s\n", $1, sep, $3, sep, $4, sep, g, sep, $6, sep, $7}' /etc/passwd >> "$hedef_dosya"
    echo "$hedef_dosya"
}
