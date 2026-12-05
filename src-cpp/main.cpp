#include <windows.h>
#include <wrl.h>
#include <shlwapi.h>
#include <string>
#include <vector>
#include "webview2_sdk/build/native/include/WebView2.h"

#pragma comment(lib, "user32.lib")
#pragma comment(lib, "gdi32.lib")
#pragma comment(lib, "shlwapi.lib")
#pragma comment(lib, "ole32.lib")

using namespace Microsoft::WRL;

// Global variables
ICoreWebView2Controller* g_controller = nullptr;
ICoreWebView2* g_webview = nullptr;
EventRegistrationToken g_webResourceRequestedToken;
HWND g_hWnd = nullptr;

// Custom message to trigger deferred navigation
#define WM_NAVIGATE_HOME (WM_APP + 1)

// Helper to convert Wide string to UTF-8
std::string WideToUtf8(const std::wstring& wstr) {
    if (wstr.empty()) return std::string();
    int size_needed = WideCharToMultiByte(CP_UTF8, 0, &wstr[0], (int)wstr.size(), NULL, 0, NULL, NULL);
    std::string strTo(size_needed, 0);
    WideCharToMultiByte(CP_UTF8, 0, &wstr[0], (int)wstr.size(), &strTo[0], size_needed, NULL, NULL);
    return strTo;
}

// Logging helper
void Log(const std::wstring& msg) {
    FILE* f = nullptr;
    fopen_s(&f, "debug.log", "ab");
    if (f) {
        std::string utf8Msg = WideToUtf8(msg);
        fprintf(f, "%s\n", utf8Msg.c_str());
        fclose(f);
    }
}

// Helper to check if file exists
bool FileExists(const std::wstring& path) {
    DWORD dwAttrib = GetFileAttributesW(path.c_str());
    bool exists = (dwAttrib != INVALID_FILE_ATTRIBUTES && !(dwAttrib & FILE_ATTRIBUTE_DIRECTORY));
    Log(L"FileExists: " + path + L" -> " + (exists ? L"TRUE" : L"FALSE"));
    return exists;
}

// Helper to check if directory exists
bool DirExists(const std::wstring& path) {
    DWORD dwAttrib = GetFileAttributesW(path.c_str());
    bool exists = (dwAttrib != INVALID_FILE_ATTRIBUTES && (dwAttrib & FILE_ATTRIBUTE_DIRECTORY));
    Log(L"DirExists: " + path + L" -> " + (exists ? L"TRUE" : L"FALSE"));
    return exists;
}

// Helper to percent-decode URL paths
std::wstring UrlDecode(const std::wstring& str) {
    std::wstring result;
    result.reserve(str.length());
    for (size_t i = 0; i < str.length(); ++i) {
        if (str[i] == L'%' && i + 2 < str.length()) {
            wchar_t hex[3] = { str[i + 1], str[i + 2], 0 };
            wchar_t* end;
            long val = wcstol(hex, &end, 16);
            if (end != hex) {
                result += (wchar_t)val;
                i += 2;
                continue;
            }
        }
        result += str[i];
    }
    return result;
}

// Determine MIME Type based on file extension
std::wstring GetMimeType(const std::wstring& filePath) {
    size_t dotIdx = filePath.find_last_of(L".");
    if (dotIdx == std::wstring::npos) return L"application/octet-stream";
    std::wstring ext = filePath.substr(dotIdx);
    
    // Lowercase extension
    for (auto& c : ext) c = towlower(c);
    
    if (ext == L".html" || ext == L".htm") return L"text/html; charset=utf-8";
    if (ext == L".css") return L"text/css; charset=utf-8";
    if (ext == L".js" || ext == L".mjs") return L"application/javascript; charset=utf-8";
    if (ext == L".json") return L"application/json; charset=utf-8";
    if (ext == L".png") return L"image/png";
    if (ext == L".jpg" || ext == L".jpeg") return L"image/jpeg";
    if (ext == L".gif") return L"image/gif";
    if (ext == L".svg") return L"image/svg+xml; charset=utf-8";
    if (ext == L".ico") return L"image/x-icon";
    if (ext == L".woff") return L"font/woff";
    if (ext == L".woff2") return L"font/woff2";
    if (ext == L".ttf") return L"font/ttf";
    if (ext == L".otf") return L"font/otf";
    if (ext == L".wasm") return L"application/wasm";
    
    return L"application/octet-stream";
}

// Win32 window procedure
LRESULT CALLBACK WndProc(HWND hWnd, UINT message, WPARAM wParam, LPARAM lParam) {
    switch (message) {
        case WM_NAVIGATE_HOME: {
            // Deferred navigation - called from the message loop after WebView2 is ready
            if (g_webview) {
                Log(L"WM_NAVIGATE_HOME: Navigating to https://www.tooooools.app/");
                g_webview->Navigate(L"https://www.tooooools.app/");
            }
            return 0;
        }
        case WM_SIZE: {
            if (g_controller) {
                RECT bounds;
                GetClientRect(hWnd, &bounds);
                g_controller->put_Bounds(bounds);
            }
            return DefWindowProc(hWnd, message, wParam, lParam);
        }
        case WM_DESTROY: {
            if (g_webview) {
                g_webview->remove_WebResourceRequested(g_webResourceRequestedToken);
                g_webview->Release();
                g_webview = nullptr;
            }
            if (g_controller) {
                g_controller->Close();
                g_controller->Release();
                g_controller = nullptr;
            }
            PostQuitMessage(0);
            return 0;
        }
        default:
            return DefWindowProc(hWnd, message, wParam, lParam);
    }
    return 0;
}

int WINAPI WinMain(HINSTANCE hInstance, HINSTANCE hPrevInstance, LPSTR lpCmdLine, int nCmdShow) {
    // Enable remote debugging for WebView2
    SetEnvironmentVariableW(L"WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS", L"--remote-debugging-port=9222");

    // Initialize COM library
    CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

    // Register Win32 Window Class
    const wchar_t CLASS_NAME[] = L"ToooooolsWindow";
    WNDCLASSW wc = {};
    wc.lpfnWndProc = WndProc;
    wc.hInstance = hInstance;
    wc.lpszClassName = CLASS_NAME;
    wc.hCursor = LoadCursor(nullptr, IDC_ARROW);
    wc.hIcon = LoadIcon(nullptr, IDI_APPLICATION);
    wc.hbrBackground = (HBRUSH)(COLOR_WINDOW + 1);

    RegisterClassW(&wc);

    // Configure Window Dimensions (1300x900)
    int width = 1300;
    int height = 900;
    int screenWidth = GetSystemMetrics(SM_CXSCREEN);
    int screenHeight = GetSystemMetrics(SM_CYSCREEN);
    int x = (screenWidth - width) / 2;
    int y = (screenHeight - height) / 2;

    HWND hWnd = CreateWindowExW(
        0, CLASS_NAME, L"Tooooools",
        WS_OVERLAPPEDWINDOW | WS_CLIPCHILDREN,
        x, y, width, height,
        nullptr, nullptr, hInstance, nullptr
    );

    if (!hWnd) return 0;

    ShowWindow(hWnd, nCmdShow);
    UpdateWindow(hWnd);

    wchar_t exePath[MAX_PATH];
    GetModuleFileNameW(nullptr, exePath, MAX_PATH);
    std::wstring pathStr(exePath);
    size_t lastSlash = pathStr.find_last_of(L"\\/");
    std::wstring rootDir = pathStr.substr(0, lastSlash);

    std::wstring publicDir = rootDir + L"\\public";
    if (!DirExists(publicDir)) {
        publicDir = rootDir + L"\\..\\public";
        if (!DirExists(publicDir)) {
            publicDir = rootDir + L"\\..\\..\\public";
        }
    }

    // Canonicalize path to absolute form to bypass sandboxing issues with relative segments
    wchar_t canonicalPath[MAX_PATH];
    if (GetFullPathNameW(publicDir.c_str(), MAX_PATH, canonicalPath, nullptr)) {
        publicDir = canonicalPath;
    }
    Log(L"Canonical publicDir: " + publicDir);

    // Initialize WebView2
    HRESULT hr = CreateCoreWebView2EnvironmentWithOptions(
        nullptr, nullptr, nullptr,
        Callback<ICoreWebView2CreateCoreWebView2EnvironmentCompletedHandler>(
            [hWnd, publicDir](HRESULT result, ICoreWebView2Environment* env) -> HRESULT {
                if (FAILED(result)) {
                    wchar_t buf[256];
                    swprintf_s(buf, L"Failed to create WebView2 environment: HRESULT 0x%08X\nMake sure WebView2 Runtime is installed.", result);
                    MessageBoxW(hWnd, buf, L"WebView2 Error", MB_ICONERROR);
                    return result;
                }

                env->CreateCoreWebView2Controller(hWnd,
                    Callback<ICoreWebView2CreateCoreWebView2ControllerCompletedHandler>(
                        [hWnd, env, publicDir](HRESULT result, ICoreWebView2Controller* controller) -> HRESULT {
                            if (FAILED(result)) {
                                wchar_t buf[256];
                                swprintf_s(buf, L"Failed to create WebView2 controller: HRESULT 0x%08X", result);
                                MessageBoxW(hWnd, buf, L"WebView2 Error", MB_ICONERROR);
                                return result;
                            }

                            g_controller = controller;
                            controller->get_CoreWebView2(&g_webview);

                            // Resize WebView to client area bounds
                            RECT bounds;
                            GetClientRect(hWnd, &bounds);
                            controller->put_Bounds(bounds);
                            controller->put_IsVisible(TRUE);

                             // Map the virtual host to our local folder to bypass DNS
                             ICoreWebView2_3* webview3 = nullptr;
                             if (SUCCEEDED(g_webview->QueryInterface(IID_ICoreWebView2_3, (void**)&webview3))) {
                                 Log(L"Mapping www.tooooools.app to: " + publicDir);
                                 HRESULT hrMap = webview3->SetVirtualHostNameToFolderMapping(
                                     L"www.tooooools.app",
                                     publicDir.c_str(),
                                     COREWEBVIEW2_HOST_RESOURCE_ACCESS_KIND_ALLOW
                                 );
                                 wchar_t bufMap[256];
                                 swprintf_s(bufMap, L"SetVirtualHostNameToFolderMapping result: HRESULT 0x%08X", hrMap);
                                 Log(bufMap);
                                 webview3->Release();
                             } else {
                                 Log(L"QueryInterface for ICoreWebView2_3 FAILED!");
                             }

                             // Add a resource filter for intercepting local requests
                             HRESULT hrFilter = g_webview->AddWebResourceRequestedFilter(
                                 L"*",
                                 COREWEBVIEW2_WEB_RESOURCE_CONTEXT_ALL
                             );
                             wchar_t bufFilter[256];
                             swprintf_s(bufFilter, L"AddWebResourceRequestedFilter result: HRESULT 0x%08X", hrFilter);
                             Log(bufFilter);

                            // Intercept resource requests to handle Clean URLs, Directory index routing, and RSC blocks
                            Log(L"Registering WebResourceRequested...");
                            HRESULT hrReg = g_webview->add_WebResourceRequested(
                                Callback<ICoreWebView2WebResourceRequestedEventHandler>(
                                    [env, publicDir](ICoreWebView2* sender, ICoreWebView2WebResourceRequestedEventArgs* args) -> HRESULT {
                                        ICoreWebView2WebResourceRequest* request = nullptr;
                                        args->get_Request(&request);
                                        if (!request) return S_OK;

                                        wchar_t* uri = nullptr;
                                        request->get_Uri(&uri);
                                        if (!uri) {
                                            request->Release();
                                            return S_OK;
                                        }

                                        std::wstring uriStr(uri);
                                        CoTaskMemFree(uri);
                                        request->Release();

                                        Log(L"Request URI: " + uriStr);

                                        // Next.js RSC requests intercept -> Return 404 (Triggers hard-navigation fallback)
                                        if (uriStr.find(L"_rsc") != std::wstring::npos) {
                                            Log(L"RSC Intercepted: " + uriStr);
                                            ICoreWebView2WebResourceResponse* response = nullptr;
                                            env->CreateWebResourceResponse(nullptr, 404, L"Not Found", L"", &response);
                                            if (response) {
                                                args->put_Response(response);
                                                response->Release();
                                            }
                                            return S_OK;
                                        }

                                        std::wstring prefix = L"https://www.tooooools.app";
                                        if (uriStr.find(prefix) != 0) return S_OK;

                                        std::wstring relativePath = uriStr.substr(prefix.length());

                                        // Remove query strings
                                        size_t qIdx = relativePath.find(L"?");
                                        if (qIdx != std::wstring::npos) {
                                            relativePath = relativePath.substr(0, qIdx);
                                        }

                                        // URL percent-decode path
                                        relativePath = UrlDecode(relativePath);

                                        // Strip leading slash
                                        if (!relativePath.empty() && relativePath[0] == L'/') {
                                            relativePath = relativePath.substr(1);
                                        }

                                        std::wstring localPath = publicDir + L"\\" + relativePath;

                                        // Normalize slashes
                                        for (auto& c : localPath) {
                                            if (c == L'/') c = L'\\';
                                        }

                                        // If local path is a directory, resolve index.html
                                        if (DirExists(localPath)) {
                                            if (!localPath.empty() && localPath.back() != L'\\') {
                                                localPath += L'\\';
                                            }
                                            localPath += L"index.html";
                                        }
                                        // Clean URL mapping: If file does not exist, check for index.html or .html extension
                                        else if (!FileExists(localPath)) {
                                            size_t dotIdx = localPath.find_last_of(L".");
                                            size_t slashIdx = localPath.find_last_of(L"\\");
                                            if (dotIdx == std::wstring::npos || (slashIdx != std::wstring::npos && dotIdx < slashIdx)) {
                                                std::wstring htmlPath = localPath + L".html";
                                                if (FileExists(htmlPath)) {
                                                    localPath = htmlPath;
                                                } else {
                                                    std::wstring indexPath = localPath + L"\\index.html";
                                                    if (FileExists(indexPath)) {
                                                        localPath = indexPath;
                                                    }
                                                }
                                            }
                                        }

                                        Log(L"Resolved localPath: " + localPath);

                                        // Serve the file if found
                                        if (!FileExists(localPath)) {
                                            Log(L"File NOT found: " + localPath);
                                            ICoreWebView2WebResourceResponse* response = nullptr;
                                            env->CreateWebResourceResponse(nullptr, 404, L"Not Found", L"", &response);
                                            if (response) {
                                                args->put_Response(response);
                                                response->Release();
                                            }
                                            return S_OK;
                                        }

                                        // Open stream to local file
                                        IStream* stream = nullptr;
                                        HRESULT hr = SHCreateStreamOnFileW(localPath.c_str(), STGM_READ, &stream);
                                        if (FAILED(hr)) {
                                            Log(L"SHCreateStreamOnFileW FAILED for " + localPath);
                                            ICoreWebView2WebResourceResponse* response = nullptr;
                                            env->CreateWebResourceResponse(nullptr, 500, L"Internal Server Error", L"", &response);
                                            if (response) {
                                                args->put_Response(response);
                                                response->Release();
                                            }
                                            return S_OK;
                                        }

                                        // Generate response headers
                                        std::wstring mimeType = GetMimeType(localPath);
                                        std::wstring headers = L"Content-Type: " + mimeType + L"\r\nAccess-Control-Allow-Origin: *\r\nCache-Control: no-cache";

                                        ICoreWebView2WebResourceResponse* response = nullptr;
                                        hr = env->CreateWebResourceResponse(stream, 200, L"OK", headers.c_str(), &response);
                                        if (SUCCEEDED(hr) && response) {
                                            Log(L"Serving file: " + localPath + L" (" + mimeType + L")");
                                            args->put_Response(response);
                                            response->Release();
                                        } else {
                                            Log(L"CreateWebResourceResponse FAILED");
                                        }

                                        stream->Release();
                                        return S_OK;
                                    }
                                ).Get(),
                                &g_webResourceRequestedToken
                            );
                            wchar_t bufReg[256];
                            swprintf_s(bufReg, L"add_WebResourceRequested result: HRESULT 0x%08X", hrReg);
                            Log(bufReg);

                            // Defer navigation to the message loop. Navigate() called
                            // directly from the controller callback gets silently dropped.
                            // PostMessage queues WM_NAVIGATE_HOME for the next loop iteration.
                            Log(L"Posting WM_NAVIGATE_HOME to defer navigation...");
                            PostMessage(hWnd, WM_NAVIGATE_HOME, 0, 0);
                            return S_OK;
                        }
                    ).Get()
                );
                return S_OK;
            }
        ).Get()
    );

    // Message Loop
    MSG msg;
    while (GetMessage(&msg, nullptr, 0, 0)) {
        TranslateMessage(&msg);
        DispatchMessage(&msg);
    }

    CoUninitialize();
    return (int)msg.wParam;
}
