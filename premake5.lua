newoption {
	trigger     = "glfwdir64",
	value       = "PATH",
	description = "Directory of glfw",
	default     = "vendor/glfw-3.4.bin.WIN64",
}

newoption {
	trigger     = "glfwdir32",
	value       = "PATH",
	description = "Directory of glfw",
	default     = "vendor/glfw-3.4.bin.WIN32",
}

newoption {
	trigger     = "with-asan",
	description = "Build with address sanitizer"
}

newoption {
	trigger     = "with-librw",
	description = "Build and use librw from this solution"
}

newoption {
	trigger     = "with-opus",
	description = "Build with opus"
}

newoption {
	trigger     = "with-lto",
	description = "Build with link time optimization"
}

newoption {
	trigger     = "no-git-hash",
	description = "Don't print git commit hash into binary"
}

newoption {
	trigger     = "no-full-paths",
	description = "Don't print full paths into binary"
}

newoption {
	trigger     = "with-discord-rpc",
	description = "Build and use discord-rpc from this solution"
}

newoption {
	trigger     = "no-modloader",
	description = "Disable optional Mod Loader resource support"
}

newoption {
	trigger     = "with-legacy-asi",
	description = "Build the experimental Windows x86 original-ASI compatibility target"
}

newoption {
	trigger     = "with-bundled-legacy-asi",
	description = "Use private x86 audio DLL names when packaging Legacy ASI with the main game"
}

local legacyAsi = _OPTIONS["with-legacy-asi"] ~= nil
local bundledLegacyAsi = _OPTIONS["with-bundled-legacy-asi"] ~= nil
local legacySuffix = bundledLegacyAsi and "-legacy-bundled" or (legacyAsi and "-legacy" or "")
local legacyBuildDir = bundledLegacyAsi and "build/legacy-asi-bundled" or "build/legacy-asi"
if bundledLegacyAsi and (not legacyAsi or (_ACTION and not _ACTION:match("^vs"))) then
	error("--with-bundled-legacy-asi requires --with-legacy-asi and a Visual Studio generator")
end
if legacyAsi and os.target() ~= "windows" then
	error("--with-legacy-asi requires Windows x86; for Linux use the separate x86 package via reVC-legacy-asi and Wine (docs/LegacyASI.md), not the native ELF/WGPU build")
end

require("autoconf")

if(_OPTIONS["with-librw"]) then
	Librw = "vendor/librw"
else
	Librw = os.getenv("LIBRW") or "vendor/librw"
end

if(_OPTIONS["with-discord-rpc"]) then
	Dsrpc = "vendor/discord-rpc"
else
	Dsrpc = os.getenv("discordrpc") or "vendor/discord-rpc"
end

function getsys(a)
	if a == 'windows' then
		return 'win'
	end
	return a
end

function getarch(a)
	if a == 'x86_64' then
		return 'amd64'
	elseif a == 'ARM' then
		return 'arm'
	elseif a == 'ARM64' then
		return 'arm64'
	end
	return a
end

workspace (legacyAsi and "reVC-legacy-asi" or "reVC")
	language "C++"
	cppdialect "C++23"
	configurations { "Debug", "Release" }
	startproject "reVC"
	location (legacyAsi and legacyBuildDir or "build")
	if legacyAsi then
		objdir (legacyBuildDir .. "/obj/%{cfg.platform}/%{cfg.buildcfg}/%{prj.name}")
	end
	symbols "Full"
	staticruntime "off"
	if _OPTIONS["no-modloader"] then
		defines { "REVC_NO_MODLOADER" }
	end

	if _OPTIONS["with-asan"] then
		buildoptions { "-fsanitize=address -g3 -fno-omit-frame-pointer" }
		linkoptions { "-fsanitize=address" }
	end

	filter { "system:windows" }
		if legacyAsi then
			-- A separate solution prevents enabling the ABI in x64, WGPU, or
			-- native Unix configurations by accidentally choosing a platform.
			platforms {
				"win-x86-librw_d3d9-oal",
				"win-x86-librw_gl3_glfw-oal",
			}
		else
			configurations { "Vanilla" }
			platforms {
				"win-x86-RW34_d3d8-mss",
				"win-x86-librw_d3d9-mss",
				"win-x86-librw_gl3_glfw-mss",
				"win-x86-RW34_d3d8-oal",
				"win-x86-librw_d3d9-oal",
				"win-x86-librw_gl3_glfw-oal",
				"win-amd64-librw_d3d9-oal",
				"win-amd64-librw_gl3_glfw-oal",
				"win-amd64-librw_wgpu-oal",
			}
		end

	filter { "system:linux" }
		platforms {
			"linux-x86-librw_gl3_glfw-oal",
			"linux-amd64-librw_gl3_glfw-oal",
			"linux-arm-librw_gl3_glfw-oal",
			"linux-arm64-librw_gl3_glfw-oal",
		}

	filter { "system:bsd" }
		platforms {
			"bsd-x86-librw_gl3_glfw-oal",
			"bsd-amd64-librw_gl3_glfw-oal",
			"bsd-amd64-librw_wgpu-oal",
			"bsd-arm-librw_gl3_glfw-oal",
			"bsd-arm64-librw_gl3_glfw-oal"
		}

	filter { "system:macosx" }
		platforms {
			"macosx-arm64-librw_gl3_glfw-oal",
			"macosx-amd64-librw_gl3_glfw-oal",
		}

	filter "configurations:Debug"
		defines { "DEBUG" }

	filter "configurations:not Debug"
		defines { "NDEBUG" }
		optimize "Speed"
		if(_OPTIONS["with-lto"]) then
			flags { "LinkTimeOptimization" }
		end

	filter { "platforms:win*" }
		system "windows"

	filter { "platforms:linux*" }
		system "linux"

	filter { "platforms:bsd*" }
		system "bsd"

	filter { "platforms:macosx*" }
		system "macosx"

	filter { "platforms:*x86*" }
		architecture "x86"

	filter { "platforms:*amd64*" }
		architecture "amd64"

	filter { "platforms:*arm*" }
		architecture "ARM"

	filter { "platforms:macosx-arm64-*", "files:**.cpp"}
		buildoptions { "-target", "arm64-apple-macos14", "-std=gnu++23" }

	filter { "platforms:macosx-arm64-*", "files:**.c"}
		buildoptions { "-target", "arm64-apple-macos14" }

	filter { "platforms:macosx-amd64-*", "files:**.cpp"}
		buildoptions { "-target", "x86_64-apple-macos14", "-std=gnu++23" }

	filter { "platforms:macosx-amd64-*", "files:**.c"}
		buildoptions { "-target", "x86_64-apple-macos14" }

	filter { "platforms:*librw_d3d9*" }
		defines { "RW_D3D9" }
		if(not _OPTIONS["with-librw"]) then
			libdirs { path.join(Librw, "lib/win-%{getarch(cfg.architecture)}-d3d9/%{cfg.buildcfg}") }
		end

	filter "platforms:*librw_gl3_glfw*"
		defines { "RW_GL3" }
		defines { "LIBRW_GLFW" }
		if(not _OPTIONS["with-librw"]) then
			libdirs { path.join(Librw, "lib/%{getsys(cfg.system)}-%{getarch(cfg.architecture)}-gl3/%{cfg.buildcfg}") }
		end

	filter "platforms:*x86-librw_gl3_glfw*"
		includedirs { path.join(_OPTIONS["glfwdir32"], "include") }

	filter "platforms:*amd64-librw_gl3_glfw*"
		includedirs { path.join(_OPTIONS["glfwdir64"], "include") }

	-- WebGPU backend (wgpu-native + GLFW). amd64 only: wgpu-native ships no
	-- 32-bit Windows library. Applies to both the librw static lib (so the
	-- src/wgpu/*.cpp #ifdef RW_WGPU sources activate) and the reVC app.
	filter "platforms:*librw_wgpu*"
		defines { "RW_WGPU" }
		defines { "LIBRW_GLFW" }

	filter "platforms:win*librw_wgpu*"
		includedirs { path.join(Librw, "external/wgpu-native/windows-x64/include") }
		includedirs { path.join(_OPTIONS["glfwdir64"], "include") }

	-- wgpu-native and GLFW from ports
	filter "platforms:bsd*librw_wgpu*"
		defines { "LIBRW_WGPU_SYSTEM" }
		externalincludedirs { "/usr/local/include" }
		libdirs { "/usr/local/lib" }

	filter  {}

    function setpaths (gamepath, exepath)
       if (gamepath) then
          postbuildcommands {
             '{COPYFILE} "%{cfg.buildtarget.abspath}" "' .. gamepath .. '%{cfg.buildtarget.name}"'
          }
          debugdir (gamepath)
          if (exepath) then
			 -- Used VS variable $(TargetFileName) because it doesn't accept premake tokens. Does debugcommand even work outside VS??
             debugcommand (gamepath .. "$(TargetFileName)")
             dir, file = exepath:match'(.*/)(.*)'
             debugdir (gamepath .. (dir or ""))
          end
       end
    end

if(_OPTIONS["with-librw"]) then
project "librw"
	kind "StaticLib"
	targetname "rw"
	targetdir(path.join(Librw, "lib/%{cfg.platform}" .. legacySuffix .. "/%{cfg.buildcfg}"))
	files { path.join(Librw, "src/*.*") }
	files { path.join(Librw, "src/*/*.*") }
	files { path.join(Librw, "src/gl/*/*.*") }

	filter { "platforms:*x86*" }
		architecture "x86"

	filter { "platforms:*amd64*" }
		architecture "amd64"

	filter "platforms:win*"
		defines { "_CRT_SECURE_NO_WARNINGS", "_CRT_NONSTDC_NO_DEPRECATE" }
		staticruntime "on"
		buildoptions { "/Zc:sizedDealloc-" }

	filter "platforms:bsd*"
		externalincludedirs { "/usr/local/include" }
		libdirs { "/usr/local/lib" }

	-- Support MacPorts and Homebrew
	filter "platforms:macosx-arm64-*"
		includedirs { "/opt/local/include" }
		includedirs {"/opt/homebrew/include" }
		libdirs { "/opt/local/lib" }
		libdirs { "/opt/homebrew/lib" }
		
	filter "platforms:macosx-amd64-*"
		includedirs { "/opt/local/include" }
		includedirs {"/usr/local/include" }
		libdirs { "/opt/local/lib" }
		libdirs { "/usr/local/lib" }
		
	filter "platforms:*gl3_glfw*"
		staticruntime "off"

	-- wgpu uses the same prebuilt glfw3.lib (dynamic CRT) as gl3, so match /MD
	filter "platforms:*librw_wgpu*"
		staticruntime "off"

	filter "platforms:*RW34*"
		flags { "ExcludeFromBuild" }
	filter  {}
end

if(_OPTIONS["with-discord-rpc"]) then
project "discord-rpc"
	kind "StaticLib"
	targetname "discord-rpc"

	includedirs {
		path.join(Dsrpc, "include"),
		path.join(Dsrpc, "thirdparty/rapidjson/include")
	}

	--defines {
		--"DISCORD_DISABLE_IO_THREAD"
	--}

	files {
		path.join(Dsrpc, "include/*"),
		path.join(Dsrpc, "src/discord_rpc.cpp"),
		path.join(Dsrpc, "src/rpc_connection.cpp"),
		path.join(Dsrpc, "src/serialization.cpp"),
		path.join(Dsrpc, "src/connection_win.cpp"),
		path.join(Dsrpc, "src/discord_register_win.cpp"),
	}
	
	filter "platforms:win*"
		staticruntime "on"

	filter "platforms:*gl3_glfw*"
		staticruntime "off"

	-- match reVC/librw dynamic CRT on the wgpu platform (glfw3.lib is /MD)
	filter "platforms:*librw_wgpu*"
		staticruntime "off"

	filter {}
end

local function addSrcFiles( prefix )
	return prefix .. "/*cpp", prefix .. "/*.h", prefix .. "/*.c", prefix .. "/*.ico", prefix .. "/*.rc"
end

project "reVC"
	kind (legacyAsi and "SharedLib" or "WindowedApp")
	targetname (legacyAsi and "reVC-core" or "reVC")
	targetdir ("bin/%{cfg.platform}" .. legacySuffix .. "/%{cfg.buildcfg}")
	-- Stage documented, empty defaults without adding a CMake/Python dependency
	-- to Premake builds. Never overwrite an existing opt-in manifest on rebuild.
	local legacyPackage = path.getabsolute("utils/legacy-asi/package/legacy-asi")
	filter "platforms:win*"
		postbuildcommands {
			'{MKDIR} "%{cfg.buildtarget.directory}/legacy-asi"',
			'if not exist "%{cfg.buildtarget.directory}/legacy-asi/enabled.ini" {COPYFILE} "' .. legacyPackage .. '/enabled.ini" "%{cfg.buildtarget.directory}/legacy-asi/enabled.ini"',
			'if not exist "%{cfg.buildtarget.directory}/legacy-asi/README.txt" {COPYFILE} "' .. legacyPackage .. '/README.txt" "%{cfg.buildtarget.directory}/legacy-asi/README.txt"',
		}
	filter "platforms:not win*"
		postbuildcommands {
			'{MKDIR} "%{cfg.buildtarget.directory}/legacy-asi"',
			'if [ ! -e "%{cfg.buildtarget.directory}/legacy-asi/enabled.ini" ] && [ ! -L "%{cfg.buildtarget.directory}/legacy-asi/enabled.ini" ]; then {COPYFILE} "' .. legacyPackage .. '/enabled.ini" "%{cfg.buildtarget.directory}/legacy-asi/enabled.ini"; fi',
			'if [ ! -e "%{cfg.buildtarget.directory}/legacy-asi/README.txt" ] && [ ! -L "%{cfg.buildtarget.directory}/legacy-asi/README.txt" ]; then {COPYFILE} "' .. legacyPackage .. '/README.txt" "%{cfg.buildtarget.directory}/legacy-asi/README.txt"; fi',
		}
	filter {}
	if legacyAsi then
		defines { "REVC_LEGACY_ASI", "REVC_LEGACY_ASI_CORE_DLL" }
		if bundledLegacyAsi then
			defines { "REVC_LEGACY_ASI_BUNDLED" }
		end
		postbuildcommands {
			'{COPYFILE} "' .. path.getabsolute("utils/legacy-asi/linux/reVC-legacy-asi") .. '" "%{cfg.buildtarget.directory}/reVC-legacy-asi"'
		}
		dependson { "legacy-launcher", "legacy-bootstrap" }
		-- Leave the original VC address region free for the checked ABI arena.
		-- ASLR remains enabled; the runtime still validates the reservation.
		linkoptions { "/BASE:0x20000000" }
	end

	if(_OPTIONS["with-librw"]) then
		dependson "librw"
	end

	if(_OPTIONS["with-discord-rpc"]) then
		defines { "USE_DISCORD_RPC" }
		dependson "discord-rpc"
		includedirs { path.join(Dsrpc, "include") }
    	links { "discord-rpc" } 
	end

	files { addSrcFiles("src") }
	files { addSrcFiles("src/animation") }
	files { addSrcFiles("src/audio") }
	files { addSrcFiles("src/audio/eax") }
	files { addSrcFiles("src/audio/oal") }
	files { addSrcFiles("src/buildings") }
	files { addSrcFiles("src/collision") }
	files { addSrcFiles("src/control") }
	files { addSrcFiles("src/core") }
	files { addSrcFiles("src/entities") }
	files { addSrcFiles("src/math") }
	files { addSrcFiles("src/modelinfo") }
	files { addSrcFiles("src/objects") }
	files { addSrcFiles("src/peds") }
	files { addSrcFiles("src/renderer") }
	files { addSrcFiles("src/rw") }
	files { addSrcFiles("src/save") }
	files { addSrcFiles("src/skel") }
	files { addSrcFiles("src/skel/glfw") }
	files { addSrcFiles("src/text") }
	files { addSrcFiles("src/vehicles") }
	files { addSrcFiles("src/weapons") }
	files { addSrcFiles("src/extras") }
	if(not _OPTIONS["no-git-hash"]) then
		if legacyAsi then
			-- Do not regenerate the normal build's shared source file.
			removefiles { "src/extras/GitSHA1.cpp" }
			files { legacyBuildDir .. "/GitSHA1.cpp" }
		else
			files { "src/extras/GitSHA1.cpp" } -- this won't be in repo in first build
		end
	else
		removefiles { "src/extras/GitSHA1.cpp" } -- but it will be everytime after
	end

	includedirs { "src" }
	includedirs { "src/animation" }
	includedirs { "src/audio" }
	includedirs { "src/audio/eax" }
	includedirs { "src/audio/oal" }
	includedirs { "src/buildings" }
	includedirs { "src/collision" }
	includedirs { "src/control" }
	includedirs { "src/core" }
	includedirs { "src/entities" }
	includedirs { "src/math" }
	includedirs { "src/modelinfo" }
	includedirs { "src/objects" }
	includedirs { "src/peds" }
	includedirs { "src/renderer" }
	includedirs { "src/rw" }
	includedirs { "src/save/" }
	includedirs { "src/skel/" }
	includedirs { "src/skel/glfw" }
	includedirs { "src/text" }
	includedirs { "src/vehicles" }
	includedirs { "src/weapons" }
	includedirs { "src/extras" }

	if(not _OPTIONS["no-git-hash"]) then
		defines { "USE_OUR_VERSIONING" }
	end

	if _OPTIONS["with-opus"] then
		includedirs { "vendor/ogg/include" }
		includedirs { "vendor/opus/include" }
		includedirs { "vendor/opusfile/include" }
	end

	filter "configurations:Vanilla"
		defines { "VANILLA_DEFINES" }

	filter "platforms:*mss"
		defines { "AUDIO_MSS" }
		includedirs { "vendor/milessdk/include" }
		libdirs { "vendor/milessdk/lib" }

	if _OPTIONS["with-opus"] then
		filter "platforms:win*"
			libdirs { "vendor/ogg/win32/VS2015/Win32/%{cfg.buildcfg}" }
			libdirs { "vendor/opus/win32/VS2015/Win32/%{cfg.buildcfg}" }
			libdirs { "vendor/opusfile/win32/VS2015/Win32/Release-NoHTTP" }
		filter {}
		defines { "AUDIO_OPUS" }
	end

	filter "platforms:*oal"
		defines { "AUDIO_OAL" }

	filter {}
	if(not legacyAsi and os.getenv("GTA_VC_RE_DIR")) then
		setpaths(os.getenv("GTA_VC_RE_DIR") .. "/", "%(cfg.buildtarget.name)")
	end

	filter "platforms:win*"
		files { addSrcFiles("src/skel/win") }
		includedirs { "src/skel/win" }
		buildoptions { "/Zc:sizedDealloc-" }
		linkoptions "/SAFESEH:NO"
		characterset ("MBCS")
		targetextension (legacyAsi and ".dll" or ".exe")
		if(_OPTIONS["no-full-paths"]) then
			usefullpaths "off"
			linkoptions "/PDBALTPATH:%_PDB%"
		end
		if(_OPTIONS["with-librw"]) then
			-- external librw is dynamic
			staticruntime "on"
		end
		if(not _OPTIONS["no-git-hash"]) then
			if legacyAsi then
				prebuildcommands {
					'"' .. path.getabsolute("printHash.bat") .. '" "' .. path.getabsolute(legacyBuildDir .. "/GitSHA1.cpp") .. '"'
				}
			else
				prebuildcommands { '"%{prj.location}..\\printHash.bat" "%{prj.location}..\\src\\extras\\GitSHA1.cpp"' }
			end
		end

	filter "platforms:not win*"
		if(not _OPTIONS["no-git-hash"]) then
			prebuildcommands { '"%{prj.location}/../printHash.sh" "%{prj.location}/../src/extras/GitSHA1.cpp"' }
		end

	filter "platforms:win*glfw*"
		staticruntime "off"

	-- wgpu platform name has no "glfw" token; link dynamic CRT to match glfw3.lib
	filter "platforms:win*librw_wgpu*"
		staticruntime "off"
		
	filter "platforms:*glfw*"
		premake.modules.autoconf.parameters = "-lglfw -lX11"
		autoconfigure {
			-- iterates all configs and runs on them
			["dontWrite"] = function (cfg)
				check_symbol_exists(cfg, "haveX11", "glfwGetX11Display", { "X11/Xlib.h", "X11/XKBlib.h", "GLFW/glfw3.h", "GLFW/glfw3native.h" }, "GLFW_EXPOSE_NATIVE_X11")
				if cfg.autoconf["haveX11"] ~= nil and cfg.autoconf["haveX11"] == 1 then
					table.insert(cfg.links, "X11")
					table.insert(cfg.defines, "GET_KEYBOARD_INPUT_FROM_X11")
				end
			end
		}

	filter "platforms:win*oal"
		includedirs { "vendor/openal-soft/include" }
		includedirs { "vendor/libsndfile/include" }
		includedirs { "vendor/mpg123/include" }

	filter "platforms:win-x86*oal"
		if bundledLegacyAsi then
			-- The pragmas still use the standard .lib filenames; these import
			-- libraries record distinct x86 DLL names so the packages can share
			-- a directory with the native Windows build.
			libdirs { legacyBuildDir .. "/bundled-audio/lib" }
		else
			libdirs { "vendor/mpg123/lib/Win32" }
			libdirs { "vendor/libsndfile/lib/Win32" }
			libdirs { "vendor/openal-soft/libs/Win32" }
		end

	filter "platforms:win-amd64*oal"
		libdirs { "vendor/mpg123/lib/Win64" }
		libdirs { "vendor/libsndfile/lib/Win64" }
		libdirs { "vendor/openal-soft/libs/Win64" }

	filter "platforms:linux*oal"
		links { "openal", "mpg123", "sndfile", "pthread" }
		
	filter "platforms:bsd*oal"
		links { "openal", "mpg123", "sndfile", "pthread" }

	filter "platforms:macosx*oal"
		links { "openal", "mpg123", "sndfile", "pthread" }
		
	filter "platforms:macosx-arm64-*oal"
		includedirs { "/opt/homebrew/opt/openal-soft/include" }
		libdirs { "/opt/homebrew/opt/openal-soft/lib" }
		
	filter "platforms:macosx-amd64-*oal"
		includedirs { "/usr/local/opt/openal-soft/include" }
		libdirs { "/usr/local/opt/openal-soft/lib" }

	if _OPTIONS["with-opus"] then
		filter {}
		links { "libogg" }
		links { "opus" }
		links { "opusfile" }
	end

	filter "platforms:*RW34*"
		includedirs { "sdk/rwsdk/include/d3d8" }
		libdirs { "sdk/rwsdk/lib/d3d8/release" }
		links { "rwcore", "rpworld", "rpmatfx", "rpskin", "rphanim", "rtbmp", "rtquat", "rtanim", "rtcharse", "rpanisot" }
		defines { "RWLIBS" }
		linkoptions "/SECTION:_rwcseg,ER!W /MERGE:_rwcseg=.text"

	filter "platforms:*librw*"
		defines { "LIBRW" }
		files { addSrcFiles("src/fakerw") }
		includedirs { "src/fakerw" }
		includedirs { Librw }
		if(_OPTIONS["with-librw"]) then
			libdirs { "vendor/librw/lib/%{cfg.platform}" .. legacySuffix .. "/%{cfg.buildcfg}" }
		end
		links { "rw" }

	filter "platforms:*d3d9*"
		defines { "USE_D3D9" }
		links { "d3d9" }

	filter "platforms:*x86*d3d*"
		includedirs { "sdk/dx8sdk/include" }
		libdirs { "sdk/dx8sdk/lib" }

	filter "platforms:win-x86*gl3_glfw*"
		libdirs { path.join(_OPTIONS["glfwdir32"], "lib-" .. string.gsub(_ACTION or '', "vs", "vc")) }
		links { "opengl32", "glfw3" }

	filter "platforms:win-amd64*gl3_glfw*"
		libdirs { path.join(_OPTIONS["glfwdir64"], "lib-" .. string.gsub(_ACTION or '', "vs", "vc")) }
		links { "opengl32", "glfw3" }

	filter "platforms:win-amd64*librw_wgpu*"
		libdirs { path.join(Librw, "external/wgpu-native/windows-x64/lib") }
		libdirs { path.join(_OPTIONS["glfwdir64"], "lib-" .. string.gsub(_ACTION or '', "vs", "vc")) }
		-- import lib for the DLL is literally named wgpu_native.dll.lib; the
		-- explicit .lib extension makes premake emit it verbatim (a bare
		-- "wgpu_native.dll" would be silently dropped — can't link a DLL)
		links { "wgpu_native.dll.lib", "glfw3" }
		-- ship the runtime DLL next to reVC.exe. NOTE: use an absolute source
		-- path — PostBuildEvent runs from the project dir (build/), and premake
		-- does NOT rebase raw command strings, so a relative "vendor/librw/..."
		-- would resolve to the non-existent build/vendor/librw/...
		postbuildcommands {
			'{COPYFILE} "' .. path.getabsolute(path.join(Librw, "external/wgpu-native/windows-x64/lib/wgpu_native.dll")) .. '" "%{cfg.buildtarget.directory}"'
		}

	filter "platforms:linux*gl3_glfw*"
		links { "GL", "glfw" }

	filter "platforms:bsd*gl3_glfw*"
		links { "GL", "glfw" }
		externalincludedirs { "/usr/local/include" }
		libdirs { "/usr/local/lib" }

	filter "platforms:bsd*librw_wgpu*"
		links { "wgpu_native", "glfw" }

	filter "platforms:macosx-arm64-*gl3_glfw*"
		links { "glfw" }
		linkoptions { "-framework OpenGL" }
		includedirs { "/opt/local/include" }
		includedirs {"/opt/homebrew/include" }
		libdirs { "/opt/local/lib" }
		libdirs { "/opt/homebrew/lib" }
		
	filter "platforms:macosx-amd64-*gl3_glfw*"
		links { "glfw" }
		linkoptions { "-framework OpenGL" }
		includedirs { "/opt/local/include" }
		includedirs {"/usr/local/include" }
		libdirs { "/opt/local/lib" }
		libdirs { "/usr/local/lib" }

	filter {}

if legacyAsi then
project "legacy-bootstrap"
	kind "WindowedApp"
	language "C++"
	cppdialect "C++20"
	targetname "reVC-game"
	targetdir ("bin/%{cfg.platform}" .. legacySuffix .. "/%{cfg.buildcfg}")
	staticruntime "on"
	characterset "Unicode"
	defines { "REVC_LEGACY_ASI" }
	if bundledLegacyAsi then
		defines { "REVC_LEGACY_ASI_BUNDLED" }
	end
	files { "utils/legacy-asi/launcher/bootstrap.cpp", "utils/legacy-asi/launcher/bootstrap_entry.cpp",
		"src/extras/legacy_asi_identity.cpp", "src/extras/legacy_asi_arena_protocol.h" }
	-- Fixed addresses are an explicit original-ABI requirement for this tiny
	-- opt-in image only. Never change machine policies or normal game targets.
	linkoptions { "/BASE:0x400000", "/FIXED", "/DYNAMICBASE:NO", "/INCREMENTAL:NO", "/ENTRY:LegacyBootstrapEntry" }
	filter "files:**bootstrap_entry.cpp"
		buildoptions { "/GS-", "/JMC-" }
		flags { "NoRuntimeChecks" }
	filter {}
project "legacy-launcher"
	kind "WindowedApp"
	language "C++"
	cppdialect "C++20"
	targetname "reVC"
	targetdir ("bin/%{cfg.platform}" .. legacySuffix .. "/%{cfg.buildcfg}")
	staticruntime "on"
	characterset "Unicode"
	if bundledLegacyAsi then
		defines { "REVC_LEGACY_ASI_BUNDLED" }
	end
	files { "utils/legacy-asi/launcher/launcher.cpp", "utils/legacy-asi/launcher/debug_tls.cpp",
		"utils/legacy-asi/launcher/debug_tls.h", "src/extras/legacy_asi_arena_protocol.h" }
	links { "shell32", "user32" }
end
