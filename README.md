# Pardus Kullanıcı ve Grup Yönetim Paneli (KYP)

Pardus GNU/Linux üzerinde kullanıcı ve grup yönetimi, CSV ile toplu kullanıcı aktarımı/dışa aktarımı, güvenlik denetimi, sistem raporlama, denetim logları ve `cron` otomasyonu sunan modüler Bash yönetim aracıdır. Tüm işlemler tek bir çekirdek kütüphane (`lib/cekirdek.sh`) üzerinden üç farklı kipte çalışır:

- **CLI (Komut Satırı):** Etkileşimsiz otomasyon ve doğrudan betik çağrıları (`pardus-kyp.sh`)
- **TUI (Terminal Arayüzü):** Klavye odaklı `whiptail` menüleri (`lib/tui.sh`)
- **GUI (Grafik Arayüz):** Masaüstü `zenity` pencereleri (`lib/gui.sh`)

## Test Ortamı ve Sürümler

| Bileşen | Sürüm |
| --- | --- |
| İşletim Sistemi | `Pardus GNU/Linux 25 (yirmibes)` |
| Bash | `5.2.37(1)-release (x86_64-pc-linux-gnu)` |
| `whiptail` | `0.52.25-1` |
| `zenity` | `4.1.90-1` |
| `cron` | `3.0pl1-197` |
| `shellcheck` | `0.10.0-1` |

## Dizin Yapısı

```text
pardus-kyp/
├── pardus-kyp.sh            # Ana başlatıcı, CLI argümanları, yetki kontrolü (243 satır)
├── lib/
│   ├── cekirdek.sh          # Çekirdek işlevler: 29 fonksiyon (568 satır)
│   ├── tui.sh               # whiptail terminal arayüzü: 22 fonksiyon (476 satır)
│   └── gui.sh               # zenity grafik arayüzü: 23 fonksiyon (497 satır)
├── ayarlar.conf             # Merkezi yapılandırma dosyası
├── ornek_kullanicilar.csv   # Toplu kullanıcı ekleme için örnek CSV
├── docs/                    # Ek proje dokümantasyonu
├── screenshots/             # TUI, GUI ve CLI ekran görüntüleri için ayrılan dizin
├── .gitignore               # *.log, *.tmp, rapor_*.txt, .DS_Store
└── README.md
```

Toplam betik boyutu: **1784 satır** (`pardus-kyp.sh` + `lib/*.sh`).

## Kurulum ve Bağımlılık Kontrolü

```bash
git clone https://github.com/ardacellik/pardus-kyp.git
cd pardus-kyp
chmod +x pardus-kyp.sh lib/*.sh
./pardus-kyp.sh --bagimlilik-kontrol
```

`--bagimlilik-kontrol` seçeneği `root` yetkisi gerektirmez ve `lib/cekirdek.sh:500` satırındaki `ZORUNLU_ARACLAR=("whiptail" "zenity" "crontab" "awk" "getent")` dizisini denetler. Eksik paket varsa Debian/Pardus üzerinde `sudo apt install whiptail zenity cron` ile kurulabilir.

## Yapılandırma (`ayarlar.conf`)

| Değişken | Varsayılan Değer | Açıklama |
| --- | --- | --- |
| `VARSAYILAN_KABUK` | `/bin/bash` | Yeni kullanıcılar için varsayılan giriş kabuğu |
| `MIN_UID` | `1000` | Normal kullanıcı/grup alt sınırı |
| `MAX_UID` | `60000` | Normal kullanıcı/grup üst sınırı |
| `LOG_DOSYASI` | `/var/log/pardus-kyp.log` | Ana işlem ve hata log dosyası (yazılamazsa `/tmp/pardus-kyp.log`) |
| `RAPOR_DIZINI` | `/var/log/pardus-kyp-raporlar` | Sistem raporu ve CSV çıktı dizini (yazılamazsa `/tmp/pardus-kyp-raporlar`) |
| `CSV_AYIRICI` | `,` | CSV içe/dışa aktarım ayırıcısı |
| `VARSAYILAN_CRON` | `0 8 * * *` | Varsayılan otomatik rapor zamanlama ifadesi |
| `MIN_SIFRE_UZUNLUGU` | `6` | Minimum parola uzunluğu eşiği |

## Kullanım

### Etkileşimli Arayüzler (TUI / GUI)

```bash
# Arayüz seçim ekranı (DISPLAY/WAYLAND_DISPLAY ve zenity varsa TUI/GUI seçimi açılır)
sudo ./pardus-kyp.sh

# Doğrudan terminal arayüzü (whiptail)
sudo ./pardus-kyp.sh --tui

# Doğrudan masaüstü grafik arayüzü (zenity)
sudo ./pardus-kyp.sh --gui
```

Her iki etkileşimli arayüzde şu menüler yer alır:

1. **Kullanıcı Yönetimi:** Listeleme, ekleme, silme (ev dizini onayıyla), şifre değiştirme, hesap kilitleme/kilit açma, giriş kabuğu değiştirme ve kullanıcı detayı (`id` + `passwd -S`) görüntüleme.
2. **Grup Yönetimi:** Grupları ve üyelerini listeleme, grup oluşturma, grup silme, kullanıcıyı gruba ekleme ve gruptan çıkarma.
3. **CSV Dosyasından Toplu Kullanıcı Ekleme:** Dosya doğrulamalı ve onaylı toplu kullanıcı oluşturma.
4. **Raporlama, Güvenlik ve Loglar:** Anlık sistem raporu oluşturma/görüntüleme, denetim loglarını görüntüleme, güvenlik ve yetki denetimi, log özeti ve kullanıcı listesini CSV olarak dışa aktarma.
5. **Zamanlanmış Otomatik Rapor (Cron):** Hazır zaman aralıkları (`0 8 * * *`, `0 * * * *`, `0 9 * * 1`), özel `cron` ifadesi tanımlama ve mevcut görevi kaldırma.

> **TUI ipucu:** `--scrolltext` kullanan metin pencerelerinde `Tab` → `Enter` veya `Esc` ile önceki menüye dönülür.

### Komut Satırı (CLI) Seçenekleri

`-h/--yardim` ve `--bagimlilik-kontrol` dışındaki seçenekler `root` (`sudo`) yetkisiyle çalıştırılır.

#### Genel ve Arayüz

| Seçenek | Açıklama |
| --- | --- |
| `-h`, `--yardim` | Kullanım bilgisini gösterir |
| `--bagimlilik-kontrol` | Gerekli sistem araçlarını kontrol eder |
| `-t`, `--tui` | `whiptail` terminal arayüzünü başlatır |
| `-g`, `--gui` | `zenity` grafik arayüzünü başlatır |

#### Listeleme ve Denetim

| Seçenek | Açıklama |
| --- | --- |
| `--kullanicilari-listele` | `MIN_UID`–`MAX_UID` aralığındaki kullanıcıları listeler |
| `--gruplari-listele` | Normal grupları ve `sudo`/`users` gruplarını üyeleriyle listeler |
| `--detay <kullanici>` | Kullanıcının kimlik/grup (`id`) ve parola/kilit (`passwd -S`) durumunu gösterir |
| `--oturum-acanlar` | Oturum açabilen (`nologin`/`false` dışındaki) normal kullanıcıları sıralar |
| `--guvenlik-denetimi` | UID `0` hesapları, `sudo` grubu üyeleri ve kilitli hesapları listeler |
| `--log-ozeti` | Toplam log satırı, `[HATA]` kayıt sayısı ve son 5 log satırını gösterir |

#### Kullanıcı ve Grup Yönetimi

| Seçenek | Açıklama |
| --- | --- |
| `--kullanici-ekle <ad> <sifre> [grup] [kabuk]` | Yeni kullanıcı oluşturur |
| `--kullanici-sil <ad> [evet\|hayir]` | Kullanıcıyı siler (CLI varsayılanı ev dizini silme: `evet`) |
| `--sifre-degistir <ad> <yeni_sifre>` | Kullanıcı parolasını günceller |
| `--kilitle <ad>` | Kullanıcı hesabını kilitler |
| `--kilit-ac <ad>` | Kilitli kullanıcı hesabının kilidini kaldırır |
| `--kabuk-degistir <ad> <kabuk>` | Kullanıcının oturum kabuğunu değiştirir |
| `--grup-olustur <grup>` | Yeni grup oluşturur |
| `--grup-sil <grup>` | Mevcut grubu siler |
| `--gruba-ekle <kullanici> <grup>` | Kullanıcıyı ikincil gruba ekler |
| `--gruptan-cikar <kullanici> <grup>` | Kullanıcıyı gruptan çıkarır |

#### CSV, Raporlama ve Cron Otomasyonu

| Seçenek | Açıklama |
| --- | --- |
| `--csv-ice-aktar <dosya>` | CSV dosyasından toplu kullanıcı ekler |
| `--csv-disa-aktar [hedef_dosya]` | Kullanıcı listesini CSV olarak dışa aktarır |
| `-r`, `--otomatik-rapor [hedef_dosya]` | Etkileşimsiz sistem raporu oluşturur |
| `--cron-ayarla [cron_ifadesi]` | Otomatik rapor `cron` görevini ekler veya günceller |
| `--cron-kaldir` | `PARDUS-KYP-OTOMATIK-RAPOR` etiketli `cron` görevini kaldırır |
| `--cron-durum` | Mevcut `cron` görev durumunu gösterir |

### Örnek CSV Formatı (`ornek_kullanicilar.csv`)

```csv
kullanici_adi,sifre,grup,kabuk
ahmet_yilmaz,Pardus2026!,sudo,/bin/bash
zeynep_kaya,GucluSifre123,users,/bin/bash
misafir_stajyer,Staj2026!,,/bin/sh
```

Başlık satırı (`kullanici_adi`), boş satırlar ve `#` ile başlayan yorum satırları içe aktarım sırasında otomatik atlanır (`lib/cekirdek.sh:386`).

### Hızlı CLI Örnekleri

```bash
sudo ./pardus-kyp.sh --guvenlik-denetimi
sudo ./pardus-kyp.sh --detay arda
sudo ./pardus-kyp.sh --oturum-acanlar
sudo ./pardus-kyp.sh --csv-disa-aktar /tmp/kullanicilar.csv
sudo ./pardus-kyp.sh --cron-ayarla "0 9 * * 1"
sudo ./pardus-kyp.sh --cron-durum
```

## Teknik Özellikler ve Güvenlik Korumaları

- **Katı betik ayarları:** `pardus-kyp.sh:5` üzerinde `set -uo pipefail` aktiftir ve tüm betikler `bash -n` ile `shellcheck 0.10.0-1` kontrolünden temiz geçer.
- **Regex doğrulama:** Kullanıcı ve grup adları `^[a-z_][a-z0-9_-]{0,31}$` düzenli ifadesiyle doğrulanır (`lib/cekirdek.sh:54`, `lib/cekirdek.sh:60`).
- **Sistem hesabı ve kritik grup koruması:** `root` ile aktif `SUDO_USER` hesabını silme/kilitleme engellenir (`lib/cekirdek.sh:141`, `lib/cekirdek.sh:215`). `MIN_UID`–`MAX_UID` dışındaki sistem hesapları silinemez (`lib/cekirdek.sh:154`). `root`, `sudo` ve `users` grupları silinemez (`lib/cekirdek.sh:292`).
- **Parola politikası:** Yeni kullanıcı ekleme ve parola güncellemede `MIN_SIFRE_UZUNLUGU` kontrolü uygulanır (`lib/cekirdek.sh:99`, `lib/cekirdek.sh:188`, `lib/cekirdek.sh:515`).
- **3 komutlu pipe zinciri:** `oturum_acan_kullanicilari_listele()` işlevinde `getent passwd | awk ... | sort` zinciri kullanılır (`lib/cekirdek.sh:508`).
- **Loglama ve `2>>` hata yönlendirmesi:** İşlemler zaman damgası ve kullanıcı bilgisiyle `$LOG_DOSYASI` içine yazılır, yazma hatasında `/tmp/pardus-kyp.log` yedeğine düşer (`lib/cekirdek.sh:38-39`). Hata kayıtları `2>> "$LOG_DOSYASI" >> "$LOG_DOSYASI"` ile yönlendirilir (`lib/cekirdek.sh:512`).
- **Güvenli CSV dışa aktarma:** `kullanicilari_csv_disa_aktar()` işlevi `awk` içinde açıklama (`gecos`) alanındaki çift tırnakları RFC uyumlu biçimde kaçırarak yazar (`lib/cekirdek.sh:566`).
- **Kapsamlı sistem raporu:** `sistem_raporu_olustur()` rapora normal kullanıcılar, gruplar, kilitli hesaplar (`lib/cekirdek.sh:436`) ve `sudo` grubu üyelerini (`lib/cekirdek.sh:439`) ekler.
- **Grafik oturum değişkenleri:** `sudo` altında masaüstü pencerelerinin açılabilmesi için `pardus-kyp.sh:2` satırında `DISPLAY` ve `XAUTHORITY` varsayılanları tanımlanır (`SUDO_USER` tanımlı değilse `arda` ev dizinine düşer).
- **`cron` entegrasyonu:** `crontab` kayıtları `# PARDUS-KYP-OTOMATIK-RAPOR` etiketiyle yönetildiğinden kullanıcının diğer zamanlanmış görevleri korunur (`lib/cekirdek.sh:455`, `lib/cekirdek.sh:474`, `lib/cekirdek.sh:487`).

## Zorunlu Özellikler Tablosu

Proje yönergesinin 4. bölümündeki 10 zorunlu özelliğin kod karşılıkları aşağıdadır:

| No | Özellik | Kodda Karşılandığı Dosya ve Satır | Açıklama |
| --- | --- | --- | --- |
| 1 | Üç çalışma kipi (GUI, TUI, CLI) | `pardus-kyp.sh:100-233`, `lib/tui.sh:454`, `lib/gui.sh:473` | `--tui` (`whiptail`), `--gui` (`zenity`) ve arayüzsüz CLI parametreleriyle aynı `lib/cekirdek.sh` işlevleri çağrılır. |
| 2 | Cron ile zamanlama | `lib/cekirdek.sh:455,474,487`, `pardus-kyp.sh:222-230` | `cron_gorevi_ayarla()`, `cron_gorevi_kaldir()` ve `cron_durumu_getir()` ile `crontab` yönetilir (`# PARDUS-KYP-OTOMATIK-RAPOR`). |
| 3 | Günlük (log) tutma (`>>` ve `2>>`) | `lib/cekirdek.sh:24,38-39`, `lib/cekirdek.sh:511-512` | `log_yaz()` tarihli kayıtları `>>` ile `$LOG_DOSYASI` dosyasına ekler; `komut_hata_logla()` hataları `2>>` ile yönlendirir. |
| 4 | Fonksiyonlar (en az 3) | `pardus-kyp.sh:16,58,78`, `lib/cekirdek.sh:7-568`, `lib/tui.sh:12-476`, `lib/gui.sh:12-497` | Toplam 77 fonksiyon (`pardus-kyp.sh`: 3, `cekirdek.sh`: 29, `tui.sh`: 22, `gui.sh`: 23). |
| 5 | Koşul ve döngüler (`if`, `case`, `for`/`while`) | `pardus-kyp.sh:59,81,100`, `lib/cekirdek.sh:379,501` | `if` (`pardus-kyp.sh:59`), `case` (`pardus-kyp.sh:81,100`), `while` (`lib/cekirdek.sh:379`) ve `for` (`lib/cekirdek.sh:501`) kullanılır. |
| 6 | Bash dizisi | `lib/cekirdek.sh:500-501` | `ZORUNLU_ARACLAR=("whiptail" "zenity" "crontab" "awk" "getent")` dizisi tanımlanır ve döngüde denetlenir. |
| 7 | Pipe zinciri (en az 3 komut) | `lib/cekirdek.sh:508` | `getent passwd \| awk ... \| sort` şeklinde 3 komutlu pipe zinciriyle oturum açabilen kullanıcılar sıralanır. |
| 8 | Düzenli ifade (`grep`, `sed`, `awk`) | `lib/cekirdek.sh:508,554` | `awk` içinde `$7 !~ /(nologin\|false)$/` ve `grep -c "\[HATA\]"` düzenli ifadeleri kullanılır (ek `=~` doğrulama: `lib/cekirdek.sh:54,60`). |
| 9 | Ayarlar (ayar dosyası) | `ayarlar.conf`, `lib/cekirdek.sh:7` | `ayarlari_yukle()` işlevi tüm eşik ve yol değerlerini `ayarlar.conf` dosyasından okur. |
| 10 | Hata kontrolü | `pardus-kyp.sh:5,86-98,122-239`, `lib/cekirdek.sh:43,99,141,154,292,498-502` | `set -uo pipefail`, `root_kontrol()`, `bagimlilik_kontrol()`, çıkış kodu ve parametre kontrolleri bulunur. |

## Ekran Görüntüleri

### Komut Satırı (CLI)

**1. Bağımlılık Kontrolü ve Yardım Menüsü (`--bagimlilik-kontrol`, `--yardim`)**

![CLI Bağımlılık Kontrolü ve Yardım Menüsü](screenshots/01_cli_bagimlilik_yardim.png)

**2. Kullanıcı Detayı, Oturum Açabilenler ve Güvenlik Denetimi (`--detay`, `--oturum-acanlar`, `--guvenlik-denetimi`)**

![CLI Kullanıcı Detayı ve Güvenlik Denetimi](screenshots/02_cli_denetim_detay.png)

**3. CSV Toplu İçe/Dışa Aktarım ve CRUD İşlemleri**

![CLI CSV ve CRUD İşlemleri](screenshots/03_cli_csv_ve_crud.png)

**4. Otomatik Sistem Raporu, Cron Durumu ve Log Özeti (`--otomatik-rapor`, `--cron-durum`, `--log-ozeti`)**

![CLI Sistem Raporu, Cron ve Log Özeti](screenshots/04_cli_rapor_log_cron.png)

### Terminal Arayüzü (TUI — `whiptail`)

**5. Ana Menü**

![TUI Ana Menü](screenshots/05_tui_ana_menu.png)

**6. Kullanıcı Detayı**

![TUI Kullanıcı Detayı](screenshots/06_tui_kullanici_detay.png)

**7. Sistem ve Özel Gruplar**

![TUI Sistem ve Özel Gruplar](screenshots/07_tui_gruplar.png)

**8. Güvenlik ve Yetki Denetimi**

![TUI Güvenlik ve Yetki Denetimi](screenshots/08_tui_guvenlik_denetimi.png)

### Grafik Arayüzü (GUI — `zenity`)

**9. Ana Menü**

![GUI Ana Menü](screenshots/09_gui_ana_menu.png)

**10. Kullanıcı Yönetimi Alt Menüsü**

![GUI Kullanıcı Yönetimi](screenshots/10_gui_kullanici_yonetimi.png)

**11. Sistem Raporu ve Son İşlem Logları**

![GUI Sistem Raporu ve Loglar](screenshots/11_gui_rapor_log.png)

**12. Otomatik Rapor Zamanlayıcı (Cron)**

![GUI Otomatik Rapor Zamanlayıcı](screenshots/12_gui_cron.png)

## Geliştirici

- **Arda Çelik** — Bursa Teknik Üniversitesi, Bilgisayar Mühendisliği
- Depo: <https://github.com/ardacellik/pardus-kyp>
 
## Tanıtım Videosu

**YouTube:** https://www.youtube.com/watch?v=rh17tf1tYh4



