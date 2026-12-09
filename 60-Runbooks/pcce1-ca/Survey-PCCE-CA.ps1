# Survey-PCCE-CA.ps1 - CHI DOC (read-only). Khong thay doi gi tren server.
# Chay tren may PCCE-AD (CA pccebasebs-PCCE-AD-CA), PowerShell "Run as administrator".
# Ket qua: thu muc C:\Temp\pcce-ca-survey-<thoi gian>. Khong chua private key hay mat khau.
$out = "C:\Temp\pcce-ca-survey-$(Get-Date -Format yyyyMMdd-HHmm)"
New-Item -ItemType Directory -Path $out -Force | Out-Null

# 1. Cert hien tai cua CA: han, thuat toan, do dai key, SKI
certutil -ca.cert "$out\ca-current.cer" | Out-Null
certutil -dump "$out\ca-current.cer"        > "$out\01-ca-cert-dump.txt"
certutil -cainfo                             > "$out\02-cainfo.txt"
# 2. Cau hinh CA: provider (CSP/KSP), hash, ValidityPeriod, CDP/AIA
certutil -getreg ca                          > "$out\03-ca-reg.txt"
certutil -getreg ca\csp                      > "$out\04-ca-csp.txt"
if (Test-Path C:\Windows\CAPolicy.inf) { Copy-Item C:\Windows\CAPolicy.inf "$out\05-CAPolicy.inf" }
else { "Khong co C:\Windows\CAPolicy.inf" | Out-File "$out\05-CAPolicy.txt" }
# 3. Template dang publish va danh sach cert da cap (de biet he thong nao dung CA nay)
certutil -catemplates                        > "$out\06-templates.txt"
certutil -restrict "Disposition=20" -out "RequestID,RequesterName,CommonName,CertificateTemplate,NotBefore,NotAfter,SerialNumber" -view csv > "$out\07-issued-all.csv"
# 4. Moi truong: so DC, OS, cert cua chinh may (DC cert / LDAPS), gio he thong, dung luong
nltest /dclist:pccebasebs.com                > "$out\08-dclist.txt" 2>&1
Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,LastBootUpTime | Format-List | Out-File "$out\09-os.txt"
Get-ChildItem Cert:\LocalMachine\My | Select-Object Subject,Issuer,NotBefore,NotAfter,Thumbprint | Format-List | Out-File "$out\10-local-my-certs.txt"
w32tm /query /status                         > "$out\11-time.txt" 2>&1
Get-PSDrive C | Select-Object Used,Free | Format-List | Out-File "$out\12-disk.txt"

Write-Host "Xong. Gui toan bo thu muc: $out"
