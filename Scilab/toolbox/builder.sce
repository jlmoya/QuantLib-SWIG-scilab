// ============================================================================
// sciquantlib - toolbox builder.
//
// (Re)generates the SWIG -scilab -oo gateway (libsciquantlib.dylib + the OO
// loader.sce) by invoking the existing dev build (../build.sh), bundles those
// two artifacts into sci_gateway/ (the dylib must sit beside its loader so the
// OO loader's addinter() can find it), then (re)generates the top-level
// loader.sce / unloader.sce from etc/sciquantlib.start / etc/sciquantlib.quit.
//
// This REUSES the dev build artifacts; it does not replace the dev path
// (../build.sh + ../test/ keep working unchanged).
//
// Author: Jose Moya
// ============================================================================
mode(-1);

function main_builder()
    TOOLBOX_NAME = "sciquantlib";
    toolbox_dir  = get_absolute_file_path("builder.sce");
    scilab_dir   = pathconvert(toolbox_dir + "..", %f);   // .../quantlib-swig/Scilab
    out_dir      = pathconvert(scilab_dir + filesep() + "out", %f);
    gw_dir       = pathconvert(toolbox_dir + "sci_gateway", %f);

    // Check Scilab version.
    try
        getversion("scilab");
    catch
        error(gettext("Scilab 2026 or more is required."));
    end

    // 1) (Re)build the gateway via the dev build script (swig -c++ -scilab -oo
    //    then clang++ -> out/libsciquantlib.dylib, plus out/loader.sce).
    mprintf("sciquantlib builder: running ../build.sh (swig -scilab -oo + clang++)...\n");
    build_sh = pathconvert(scilab_dir + filesep() + "build.sh", %f);
    if ~isfile(build_sh) then
        error("sciquantlib builder: ../build.sh not found at " + build_sh);
    end
    // Run from the Scilab dir; build.sh sources swig-oo/env.sh itself.
    // host() replaces the deprecated unix_g. NB their output order differs:
    // unix_g is [stdout, stat, stderr] but host is [stat, stdout, stderr], so
    // here rc is the exit status and msg the build log (2>&1 folds stderr in).
    cmd = "cd """ + scilab_dir + """ && /bin/bash build.sh 2>&1";
    [rc, msg] = host(cmd);
    if rc <> 0 then
        if ~isempty(msg) then
            mprintf("%s\n", strcat(msg, ascii(10)));
        end
        error("sciquantlib builder: ../build.sh failed (rc=" + string(rc) + ").");
    end

    // 2) Bundle the generated artifacts into sci_gateway/.
    if ~isdir(gw_dir) then
        mkdir(gw_dir);
    end
    dylib_src  = pathconvert(out_dir + filesep() + "libsciquantlib" + getdynlibext(), %f);
    loader_src = pathconvert(out_dir + filesep() + "loader.sce", %f);
    if ~isfile(dylib_src) then
        error("sciquantlib builder: expected gateway not found: " + dylib_src);
    end
    if ~isfile(loader_src) then
        error("sciquantlib builder: expected OO loader not found: " + loader_src);
    end
    mprintf("sciquantlib builder: bundling gateway into sci_gateway/...\n");
    copyfile(dylib_src,  gw_dir);
    copyfile(loader_src, pathconvert(gw_dir + filesep() + "loader.sce", %f));

    // 3) (Re)generate the top-level loader.sce / unloader.sce. These simply exec
    //    etc/sciquantlib.start / etc/sciquantlib.quit. tbx_build_loader produces
    //    exactly that when the .start file is non-empty.
    if isdef("tbx_build_loader") then
        mprintf("sciquantlib builder: generating loader.sce / unloader.sce...\n");
        tbx_build_loader(TOOLBOX_NAME, toolbox_dir);
    else
        mprintf("sciquantlib builder: modules_manager not loaded; keeping the " + ...
                "committed loader.sce / unloader.sce.\n");
    end

    mprintf("sciquantlib builder: done.\n");
endfunction

main_builder();
clear main_builder;
