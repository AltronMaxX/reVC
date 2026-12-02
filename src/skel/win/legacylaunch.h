#pragma once

#include <windows.h>
#include <shellapi.h>
#include <cwchar>
#include <string>

namespace ReVCLegacyLaunch
{

inline int
ReportError(const wchar_t *message)
{
	MessageBoxW(nullptr, message, L"reVC Legacy ASI", MB_OK | MB_ICONERROR);
	return 1;
}

inline int
StartRunner()
{
	wchar_t modulePath[4096];
	constexpr DWORD capacity = sizeof(modulePath) / sizeof(modulePath[0]);
	const DWORD length = GetModuleFileNameW(nullptr, modulePath, capacity);
	if(length == 0 || length >= capacity)
		return ReportError(L"Cannot locate the reVC installation.");

	const std::wstring module(modulePath, length);
	const auto separator = module.find_last_of(L"/\\");
	if(separator == std::wstring::npos)
		return ReportError(L"Cannot locate the reVC installation directory.");

	// No command shell, PATH search, inherited handles or user-selected
	// executable. The bundled runner still validates the legacy bootstrap.
	const std::wstring directory = module.substr(0, separator + 1);
	const std::wstring runner = directory + L"reVC-legacy-runner.bin";
	std::wstring commandLine = L"\"" + runner + L"\"";
	STARTUPINFOW startup = {};
	startup.cb = sizeof(startup);
	PROCESS_INFORMATION process = {};
	if(!CreateProcessW(runner.c_str(), &commandLine[0], nullptr, nullptr, FALSE,
	                   0, nullptr, directory.c_str(), &startup, &process)) {
		const DWORD error = GetLastError();
		wchar_t message[256];
		std::swprintf(message, sizeof(message) / sizeof(message[0]),
		              L"Could not start the bundled Legacy ASI runner (Windows error %lu). "
		              L"Extract the complete matching game archive.", error);
		return ReportError(message);
	}

	CloseHandle(process.hThread);
	DWORD status = 0;
	const bool finished = WaitForSingleObject(process.hProcess, INFINITE) == WAIT_OBJECT_0
	                      && GetExitCodeProcess(process.hProcess, &status);
	CloseHandle(process.hProcess);
	if(!finished)
		return ReportError(L"Could not read the Legacy ASI runner's exit status.");
	return static_cast<int>(status);
}

// Only an explicit switch selects Legacy. Any other launch still starts WGPU.
inline bool
TryLaunch(int &result)
{
	int argc = 0;
	wchar_t **argv = CommandLineToArgvW(GetCommandLineW(), &argc);
	if(!argv)
		return false;

	bool requested = false;
	for(int i = 1; i < argc; ++i)
		if(std::wcscmp(argv[i], L"--legacy-asi") == 0)
			requested = true;
	LocalFree(argv);
	if(!requested)
		return false;

	result = argc == 2 ? StartRunner()
	                   : ReportError(L"Use reVC.exe --legacy-asi without other arguments.");
	return true;
}

} // namespace ReVCLegacyLaunch
