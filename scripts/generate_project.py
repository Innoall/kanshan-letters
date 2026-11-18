#!/usr/bin/env python3
"""Generate a dependency-free Xcode project from the checked-in Swift sources."""
from pathlib import Path
import hashlib, json
ROOT=Path(__file__).resolve().parents[1]
def oid(s): return hashlib.sha1(s.encode()).hexdigest()[:24].upper()
def q(s): return json.dumps(str(s),ensure_ascii=False)
files=sorted((ROOT/'KanshanApp/Sources').glob('*.swift'))
obj=[]
def add(i,t):obj.append(f'\t\t{i} = {{ {t} }};')
sourcebuild=[];children=[]
for p in files:
 rel=p.relative_to(ROOT)
 ref=oid(str(rel)); b=oid('build'+str(rel))
 add(ref,f'isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {q(p.name)}; sourceTree = "<group>";')
 add(b,f'isa = PBXBuildFile; fileRef = {ref};')
 sourcebuild.append(b); children.append(ref)
resources=[];rchildren=[]
for name,typ in [('Assets.xcassets','folder.assetcatalog'),('Animations','folder'),('Sounds','folder')]:
 ref=oid('resource'+name);b=oid('buildresource'+name)
 add(ref,f'isa = PBXFileReference; lastKnownFileType = {typ}; path = {q(name)}; sourceTree = "<group>";')
 add(b,f'isa = PBXBuildFile; fileRef = {ref};');resources.append(b);rchildren.append(ref)
debugconfig=oid('debugconfig')
add(debugconfig,'isa = PBXFileReference; lastKnownFileType = text.xcconfig; path = Config/Debug.xcconfig; sourceTree = SOURCE_ROOT;')
appref=oid('product');add(appref,'isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = Kanshan.app; sourceTree = BUILT_PRODUCTS_DIR;')
srcgroup=oid('srcgroup');resgroup=oid('resgroup');appgroup=oid('appgroup');main=oid('main');products=oid('products')
add(srcgroup,f'isa = PBXGroup; children = ({",".join(children)},); path = Sources; sourceTree = "<group>";')
add(resgroup,f'isa = PBXGroup; children = ({",".join(rchildren)},); path = Resources; sourceTree = "<group>";')
add(appgroup,f'isa = PBXGroup; children = ({srcgroup},{resgroup},); path = KanshanApp; sourceTree = "<group>";')
add(products,f'isa = PBXGroup; children = ({appref},); name = Products; sourceTree = "<group>";')
add(main,f'isa = PBXGroup; children = ({appgroup},{debugconfig},{products},); sourceTree = "<group>";')
sources=oid('sources');res=oid('resources');frameworks=oid('frameworks')
add(sources,f'isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = ({",".join(sourcebuild)},); runOnlyForDeploymentPostprocessing = 0;')
add(res,f'isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = ({",".join(resources)},); runOnlyForDeploymentPostprocessing = 0;')
add(frameworks,'isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;')
project=oid('project');target=oid('target')
pcon=oid('pcon');tcon=oid('tcon')
for typ in ['project','target']:
 ids=[]
 for cfg in ['Debug','Release']:
  i=oid(typ+cfg);ids.append(i)
  settings={
   'CLANG_ENABLE_MODULES':'YES','SWIFT_VERSION':'5.0','IPHONEOS_DEPLOYMENT_TARGET':'17.0','SDKROOT':'iphoneos',
   'DEBUG_INFORMATION_FORMAT':'dwarf' if cfg=='Debug' else 'dwarf-with-dsym',
   'SWIFT_OPTIMIZATION_LEVEL':'-Onone' if cfg=='Debug' else '-O',
  }
  if typ=='target':settings.update({
   'ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon','CODE_SIGN_STYLE':'Automatic','CURRENT_PROJECT_VERSION':'7',
   'GENERATE_INFOPLIST_FILE':'NO','INFOPLIST_FILE':'KanshanApp/Info.plist','INFOPLIST_KEY_CFBundleDisplayName':'看山来信',
   'INFOPLIST_KEY_LSApplicationCategoryType':'public.app-category.lifestyle',
   'INFOPLIST_KEY_UIApplicationSceneManifest_Generation':'YES','INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents':'YES',
   'INFOPLIST_KEY_UILaunchScreen_Generation':'YES','INFOPLIST_KEY_UISupportedInterfaceOrientations':'UIInterfaceOrientationPortrait',
   'INFOPLIST_KEY_ITSAppUsesNonExemptEncryption':'NO',
   'LD_RUNPATH_SEARCH_PATHS':'$(inherited) @executable_path/Frameworks',
   'MARKETING_VERSION':'0.1.6','PRODUCT_BUNDLE_IDENTIFIER':'com.kanshan.letters','PRODUCT_NAME':'Kanshan',
   'SUPPORTED_PLATFORMS':'iphoneos iphonesimulator','SUPPORTS_MACCATALYST':'NO','TARGETED_DEVICE_FAMILY':'1',
   'SWIFT_EMIT_LOC_STRINGS':'YES','ENABLE_PREVIEWS':'YES',
  })
  if cfg=='Debug':settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']='DEBUG'
  if cfg=='Release':settings.update({'KANSHAN_API_BASE_URL':'','KANSHAN_DEVELOPMENT_TOKEN':''})
  add(i,'isa = XCBuildConfiguration; '+(f'baseConfigurationReference = {debugconfig}; ' if typ=='target' and cfg=='Debug' else '')+'name = '+cfg+'; buildSettings = {'+' '.join(k+' = '+q(v)+';' for k,v in settings.items())+'};')
 con=pcon if typ=='project' else tcon
 add(con,f'isa = XCConfigurationList; buildConfigurations = ({",".join(ids)},); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;')
add(target,f'isa = PBXNativeTarget; buildConfigurationList = {tcon}; buildPhases = ({sources},{frameworks},{res},); buildRules = (); dependencies = (); name = Kanshan; productName = Kanshan; productReference = {appref}; productType = "com.apple.product-type.application";')
add(project,f'isa = PBXProject; attributes = {{ BuildIndependentTargetsInParallel = YES; LastSwiftUpdateCheck = 1640; LastUpgradeCheck = 1640; TargetAttributes = {{ {target} = {{ CreatedOnToolsVersion = 16.4; }}; }}; }}; buildConfigurationList = {pcon}; compatibilityVersion = "Xcode 14.0"; developmentRegion = zh-Hans; hasScannedForEncodings = 0; knownRegions = ("zh-Hans",en,Base,); mainGroup = {main}; productRefGroup = {products}; projectDirPath = ""; projectRoot = ""; targets = ({target},);')
out=ROOT/'Kanshan.xcodeproj';out.mkdir(exist_ok=True)
(out/'project.pbxproj').write_text('// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 56;\n\tobjects = {\n'+'\n'.join(obj)+'\n\t};\n\trootObject = '+project+';\n}\n')
scheme=out/'xcshareddata/xcschemes';scheme.mkdir(parents=True,exist_ok=True)
(scheme/'Kanshan.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1640" version="1.3"><BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="Kanshan.app" BlueprintName="Kanshan" ReferencedContainer="container:Kanshan.xcodeproj"/></BuildActionEntry></BuildActionEntries></BuildAction><LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0"><BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="Kanshan.app" BlueprintName="Kanshan" ReferencedContainer="container:Kanshan.xcodeproj"/></BuildableProductRunnable></LaunchAction><ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"/><AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/></Scheme>''')
print(f'Generated {out.name} with {len(files)} Swift source files')
