# ZapZap AUR Kurulum Hatası (404 Not Found) Kök Neden Analizi ve Çözüm Kılavuzu

Bu belge, Arch Linux üzerinde `paru -S zapzap` komutu çalıştırıldığında karşılaşılan **HTTP 404 Not Found** paket indirme hatasının kesin kök nedenini (Root Cause Analysis - RCA), adım adım çözüm yollarını ve ayna (mirror) yenileme prosedürlerini detaylandırır.

---

## 1. Kök Neden Analizi (Root Cause Analysis)

### 1.1 Hatanın Özeti
`paru -S zapzap` ile WhatsApp istemcisi ZapZap kurulmak istendiğinde, resmi Arch Linux depolarından bir bağımlılık paketi indirilirken işlem aşağıdaki benzeri bir 404 hatasıyla kesilmektedir:

```text
error: failed retrieving file 'python-typing-inspection-0.4.4-1-any.pkg.tar.zst' from mirror.alastyr.com : The requested URL returned error: 404
warning: failed to retrieve some files
error: failed to commit transaction (failed to retrieve some files)
```

### 1.2 Bağımlılık Zinciri ve Versiyon Güncellemesi
Hata doğrudan `zapzap` paketinden veya AUR kaynak kodundan değil, Arch Linux'un resmi `extra` deposundaki bağımlılık zincirinin versiyon atlamasından kaynaklanmaktadır:

1. **AUR Bağımlılığı**: `zapzap` paketi, veri doğrulama kütüphanesi olan `python-pydantic>=1.9.1` paketine bağımlıdır.
2. **Resmi Repo Bağımlılığı**: `python-pydantic` paketi, `python-typing-inspection` paketini gerektirir.
3. **Upstream Güncelleme (14 Kasım 2026)**:
   - Arch Linux paket yöneticileri, `python-typing-inspection` paketini `0.4.4-1` sürümünden **`0.4.5-1`** sürümüne güncelledi (UTC: 2026-11-14 05:10:08 GMT).
   - Resmi aynalardan eski paket olan `0.4.4-1` derhal kaldırıldı.
4. **Yerel Veritabanı Uyuşmazlığı (Stale DB)**:
   - Kullanıcının yerel paket veritabanı (`/var/lib/pacman/sync/extra.db`) en son **13 Kasım 18:44** tarihinde senkronize edilmiş durumdaydı.
   - Bu nedenle `pacman`, `python-typing-inspection` için hâlâ `0.4.4-1` sürümünü talep etti.
   - Aynada dosya artık bulunmadığından sunucu `HTTP/1.1 404 Not Found` yanıtı döndürdü.

### 1.3 Teknik Doğrulama (HTTP Probları)

Eski paket URL'i sorgulandığında:
```bash
curl -I https://mirror.alastyr.com/archlinux/extra/os/x86_64/python-typing-inspection-0.4.4-1-any.pkg.tar.zst
```
**Dönen Yanıt**:
```http
HTTP/1.1 404 Not Found
```

Güncel `0.4.5-1` paketi sorgulandığında:
```bash
curl -I https://mirror.alastyr.com/archlinux/extra/os/x86_64/python-typing-inspection-0.4.5-1-any.pkg.tar.zst
```
**Dönen Yanıt**:
```http
HTTP/1.1 200 OK
Last-Modified: Sat, 14 Nov 2026 05:10:08 GMT
Content-Length: 26768
```

---

## 2. Adım Adım Çözüm (Step-by-Step Fix)

Arch Linux'ta "kısmi yükseltme" (partial upgrade) desteklenmez. Paket veritabanını yenileyip sistemi güncelleyerek kurulumu tamamlamak gerekir.

### Adım 1: Resmi Paket Veritabanını ve Sistemi Güncelleyin
Terminalde aşağıdaki komutu çalıştırarak yerel `core`, `extra` ve `multilib` veritabanlarını güncelleyin:

```bash
sudo pacman -Syu
```

Bu işlem `/var/lib/pacman/sync/extra.db` dosyasını yeniler ve `python-typing-inspection` paketinin `0.4.5-1` sürümüne işaret etmesini sağlar.

### Adım 2: ZapZap Kurulumunu Yeniden Başlatın
Sistem ve veritabanı güncellendikten sonra Paru ile kurulumu çalıştırın:

```bash
paru -S zapzap
```

Paru, AUR'dan `PKGBUILD` dosyasını çekecek, güncel bağımlılıkları resmi depodan 404 almadan indirecek ve ZapZap'i sorunsuz derleyip kuracaktır.

---

## 3. Ayna Gecikmesi ve Reflector ile Ayna Listesini Yenileme

Eğer `sudo pacman -Syu` çalıştırmanıza rağmen hâlâ 404 hatası alıyorsanız, `/etc/pacman.d/mirrorlist` dosyanızdaki birincil ayna upstream Arch depolarıyla henüz eşitlenmemiş (stale/out-of-sync) olabilir.

Bunu çözmek için `reflector` aracıyla en güncel ve en hızlı aynaları seçip veritabanını zorla yenileyin:

```bash
# 1. Reflector paketini yükleyin (sistemde kurulu değilse)
sudo pacman -S --needed reflector

# 2. Türkiye ve Almanya konumlu en güncel ve hızlı 10 aynayı kaydedin
sudo reflector --country Turkey,Germany --latest 10 --sort rate --save /etc/pacman.d/mirrorlist

# 3. Paket veritabanlarını zorla tazeleyin ve sistemi güncelleyin
sudo pacman -Syyu

# 4. ZapZap'i kurun
paru -S zapzap
```

---

## 4. Kurulum Sonrası Doğrulama (Post-Installation Verification)

Kurulumun başarıyla tamamlandığını doğrulamak için aşağıdaki kontrolleri yapabilirsiniz:

### 1. Paket Durumunu Sorgulama
```bash
pacman -Q zapzap
```
*Beklenen çıktı:* `zapzap 7.5.1-1` (veya üzeri güncel sürüm).

### 2. Uygulama Versiyonunu Test Etme
```bash
zapzap --version
```

### 3. Masaüstü Başlatıcısını Kontrol Etme
Rofi menüsünde (`Super + Space` veya `rofi -show drun`) "ZapZap" aratarak veya terminalden doğrudan çalıştırarak Wayland/Hyprland üzerinde açıldığını doğrulayabilirsiniz:
```bash
zapzap &
```

---

## 5. Özet Komut Referansı

| Durum | Komut |
|---|---|
| **Standart Çözüm** | `sudo pacman -Syu && paru -S zapzap` |
| **Ayna Yenilemeli Çözüm** | `sudo pacman -S --needed reflector && sudo reflector --country Turkey,Germany --latest 10 --sort rate --save /etc/pacman.d/mirrorlist && sudo pacman -Syyu && paru -S zapzap` |
| **Paru Temiz Önbellek** | `paru -Scc && paru -S --rebuild zapzap` |
| **Doğrulama** | `pacman -Q zapzap` |
