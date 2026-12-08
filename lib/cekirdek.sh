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
    aktif_kullanici="${SUDO_USER:-$USER}"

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
    [[ "$ad" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]
}

grup_adi_gecerli_mi() {
    local ad="$1"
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

    if [[ -z "$sifre" || ${#sifre} -lt 6 ]]; then
        echo "HATA: Sifre en az 6 karakter olmalidir." >&2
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

    if [[ -z "$yeni_sifre" || ${#yeni_sifre} -lt 6 ]]; then
        echo "HATA: Yeni sifre en az 6 karakter olmalidir." >&2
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
