# Personaliza a tela de privacidade do RustDeskTempTopMostWindow (WindowInjection.dll):
# troca a imagem embutida pela privacidade.png e escreve, no meio da tela, o nome do
# funcionario (do agente.json do kit) e o nome do PC. Roda no CI, antes do msbuild.
# Uso: python aplicar.py <pasta do RustDeskTempTopMostWindow>
import sys
from pathlib import Path

repo = Path(sys.argv[1]) / 'WindowInjection'
png = (Path(__file__).parent / 'privacidade.png').read_bytes()

linhas = [', '.join(f'0x{b:02x}' for b in png[i:i + 20]) for i in range(0, len(png), 20)]
(repo / 'img.cpp').write_text(
    '#include "pch.h"\n#include "./img.h"\n\nconst unsigned char g_img[] = {\n'
    + ',\n'.join(linhas) + ',\n};\n\nconst long long g_imgLen = sizeof(g_img);\n', encoding='utf-8')

TEXTO = r'''
#include <cstdlib>
#include <string>

// Hiperion: nome do funcionario gravado pelo instalador do PC da empresa (kit/instalar-pc-empresa.ps1)
static std::wstring HiperionFuncionario()
{
	wchar_t base[MAX_PATH] = { 0 };
	DWORD n = GetEnvironmentVariableW(L"ProgramData", base, MAX_PATH);
	if (n == 0 || n >= MAX_PATH)
	{
		return L"";
	}
	std::wstring caminho = std::wstring(base) + L"\\HiperionRemoteWork\\agente\\agente.json";
	HANDLE arquivo = CreateFileW(caminho.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
	if (arquivo == INVALID_HANDLE_VALUE)
	{
		return L"";
	}
	char buf[8192];
	DWORD lidos = 0;
	BOOL ok = ReadFile(arquivo, buf, sizeof(buf), &lidos, NULL);
	CloseHandle(arquivo);
	if (!ok)
	{
		return L"";
	}
	std::string txt(buf, lidos);
	size_t p = txt.find("\"funcionario\"");
	if (p == std::string::npos) return L"";
	p = txt.find(':', p);
	if (p == std::string::npos) return L"";
	p = txt.find('"', p);
	if (p == std::string::npos) return L"";
	std::string valor;
	for (size_t i = p + 1; i < txt.size() && valor.size() < 300; ++i)
	{
		char c = txt[i];
		if (c == '"') break;
		if (c != '\\' || i + 1 >= txt.size())
		{
			valor += c;
			continue;
		}
		char e = txt[++i];
		if (e == 'u' && i + 4 < txt.size())
		{
			unsigned long cp = strtoul(txt.substr(i + 1, 4).c_str(), nullptr, 16);
			i += 4;
			if (cp < 0x80)
			{
				valor += static_cast<char>(cp);
			}
			else if (cp < 0x800)
			{
				valor += static_cast<char>(0xC0 | (cp >> 6));
				valor += static_cast<char>(0x80 | (cp & 0x3F));
			}
			else
			{
				valor += static_cast<char>(0xE0 | (cp >> 12));
				valor += static_cast<char>(0x80 | ((cp >> 6) & 0x3F));
				valor += static_cast<char>(0x80 | (cp & 0x3F));
			}
		}
		else
		{
			valor += (e == 'n' || e == 'r' || e == 't') ? ' ' : e;
		}
	}
	int tam = MultiByteToWideChar(CP_UTF8, 0, valor.data(), static_cast<int>(valor.size()), NULL, 0);
	if (tam <= 0)
	{
		return L"";
	}
	std::wstring nome(tam, L'\0');
	MultiByteToWideChar(CP_UTF8, 0, valor.data(), static_cast<int>(valor.size()), &nome[0], tam);
	return nome;
}

// Hiperion: escreve o funcionario e o PC no espaco livre da imagem (coordenadas da imagem 1920x1080)
static void HiperionDesenharTexto(Gdiplus::Graphics& graphics, const Gdiplus::RectF& dest)
{
	const Gdiplus::REAL s = dest.Width / 1920.0f;
	std::wstring principal = HiperionFuncionario();
	wchar_t pc[MAX_COMPUTERNAME_LENGTH + 1] = { 0 };
	DWORD tamPc = MAX_COMPUTERNAME_LENGTH + 1;
	std::wstring linhaPc;
	if (GetComputerNameW(pc, &tamPc))
	{
		linhaPc = std::wstring(L"PC: ") + pc;
	}
	if (principal.empty())
	{
		principal = linhaPc;
		linhaPc.clear();
	}
	graphics.SetTextRenderingHint(Gdiplus::TextRenderingHintAntiAliasGridFit);
	Gdiplus::StringFormat formato;
	formato.SetAlignment(Gdiplus::StringAlignmentCenter);
	formato.SetLineAlignment(Gdiplus::StringAlignmentCenter);
	formato.SetTrimming(Gdiplus::StringTrimmingEllipsisCharacter);
	formato.SetFormatFlags(Gdiplus::StringFormatFlagsNoWrap);
	Gdiplus::FontFamily familia(L"Segoe UI");
	Gdiplus::Font grande(&familia, 64.0f * s, Gdiplus::FontStyleRegular, Gdiplus::UnitPixel);
	Gdiplus::Font medio(&familia, 36.0f * s, Gdiplus::FontStyleRegular, Gdiplus::UnitPixel);
	Gdiplus::SolidBrush branco(Gdiplus::Color(255, 255, 255, 255));
	Gdiplus::SolidBrush azul(Gdiplus::Color(255, 156, 195, 230));
	const Gdiplus::REAL margem = 80.0f * s;
	if (!principal.empty())
	{
		graphics.DrawString(principal.c_str(), -1, &grande,
			Gdiplus::RectF(dest.X + margem, dest.Y + 515.0f * s, dest.Width - 2 * margem, 110.0f * s), &formato, &branco);
	}
	if (!linhaPc.empty())
	{
		graphics.DrawString(linhaPc.c_str(), -1, &medio,
			Gdiplus::RectF(dest.X + margem, dest.Y + 620.0f * s, dest.Width - 2 * margem, 60.0f * s), &formato, &azul);
	}
}

VOID OnPaintGdiPlus(HWND hwnd, HDC hdc)
{'''

dll = repo / 'dllmain.cpp'
s = dll.read_text(encoding='utf-8-sig')
trocas = [
    ('VOID OnPaintGdiPlus(HWND hwnd, HDC hdc)\n{', TEXTO.lstrip('\n')),
    ('graphics.Clear(Gdiplus::Color::Black);', 'graphics.Clear(Gdiplus::Color(255, 22, 30, 52));'),
    ('graphics.DrawImage(bitmap, dest);', 'graphics.DrawImage(bitmap, dest);\n\t\tHiperionDesenharTexto(graphics, dest);'),
]
s = s.replace('\r\n', '\n')
for antes, depois in trocas:
    if s.count(antes) != 1:
        sys.exit(f'aplicar.py: trecho nao encontrado uma unica vez em dllmain.cpp: {antes!r}')
    s = s.replace(antes, depois)
dll.write_text(s.replace('\n', '\r\n'), encoding='utf-8')
print('tela de privacidade da Hiperion aplicada')
