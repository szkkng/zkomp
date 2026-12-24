//! Installer definitions adapted from Kompou 1.3.2 (types/msi.d.ts). See NOTICE.
//!
//! Field names and enum tags use `snake_case`. IDs, registry roots, MSI table names,
//! and column names retain their original spelling.
//!
//! For slices that encode JSON objects, each entry supplies its key through
//! a field such as `id`. The encoder omits `null` options and empty lists that
//! default to `&.{}`.
const std = @import("std");
const LazyPath = std.Build.LazyPath;
const json = @import("json.zig");

/// `kompou guid` generates GUIDs such as `"{6F1D5A0E-1D2C-4B3A-9F8E-7D6C5B4A3F21}"`.
pub const Guid = []const u8;

/// A product version such as "1.0.0". Major and minor are 0 to 255, build is
/// 0 to 65535. Windows Installer ignores a fourth field.
pub const ProductVersion = []const u8;

/// An SDDL security descriptor for the MsiLockPermissionsEx table.
/// `"D:(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;OICI;0x1301bf;;;BU)"` gives SYSTEM
/// and Administrators full control and Users permission to modify the object.
/// Replaces explicit permissions. Inherited permissions still apply unless the
/// DACL is protected ("D:P..."). [PROPERTY] expands at install time.
pub const Sddl = []const u8;

/// Folders that Windows Installer resolves itself.
pub const win_dir = struct {
    pub const target = "TARGETDIR";
    pub const program_files_64 = "ProgramFiles64Folder";
    pub const program_files = "ProgramFilesFolder";
    pub const common_files_64 = "CommonFiles64Folder";
    pub const common_files = "CommonFilesFolder";
    pub const common_app_data = "CommonAppDataFolder";
    pub const local_app_data = "LocalAppDataFolder";
    pub const app_data = "AppDataFolder";
    pub const program_menu = "ProgramMenuFolder";
    pub const start_menu = "StartMenuFolder";
    pub const startup = "StartupFolder";
    pub const desktop = "DesktopFolder";
    pub const personal = "PersonalFolder";
    pub const favorites = "FavoritesFolder";
    pub const my_pictures = "MyPicturesFolder";
    pub const send_to = "SendToFolder";
    pub const template = "TemplateFolder";
    pub const admin_tools = "AdminToolsFolder";
    pub const fonts = "FontsFolder";
    pub const system_64 = "System64Folder";
    pub const system = "SystemFolder";
    pub const system_16 = "System16Folder";
    pub const windows = "WindowsFolder";
    pub const windows_volume = "WindowsVolume";
    pub const temp = "TempFolder";
    pub const net_hood = "NetHoodFolder";
    pub const print_hood = "PrintHoodFolder";
    pub const recent = "RecentFolder";
};

/// Folder IDs for macOS packages and disk images. The paths below are the
/// per-machine defaults. For per-user packages, `mac_dir.library` resolves to
/// `~/Library`. `MacPkgSpec.install_locations` overrides the default paths.
pub const mac_dir = struct {
    /// `/Applications`
    pub const applications = "MacApplicationsFolder";
    /// `/Applications/Utilities`
    pub const utilities = "MacUtilitiesFolder";
    /// `/Library`
    pub const library = "MacLibraryFolder";
    /// `/Library/Application Support`
    pub const application_support = "MacApplicationSupportFolder";
    /// `/Library/Audio/Plug-Ins`
    pub const audio_plugins = "MacAudioPlugInsFolder";
    /// `/Library/Audio/Plug-Ins/Components` (Audio Units)
    pub const components = "MacComponentsFolder";
    /// `/Library/Audio/Plug-Ins/VST3`
    pub const vst3 = "MacVST3Folder";
    /// `/Library/Audio/Plug-Ins/VST`
    pub const vst = "MacVSTFolder";
    /// `/Library/Audio/Plug-Ins/CLAP`
    pub const clap = "MacCLAPFolder";
    /// `/Library/Application Support/Avid/Audio/Plug-Ins`
    pub const aax = "MacAAXFolder";
    /// `/Library/Audio/Presets`
    pub const audio_presets = "MacAudioPresetsFolder";
    /// `/Library/Fonts`
    pub const fonts = "MacFontsFolder";
    /// `/Library/Frameworks`
    pub const frameworks = "MacFrameworksFolder";
    /// `/Library/Preferences`
    pub const preferences = "MacPreferencesFolder";
    /// `/Library/LaunchAgents`
    pub const launch_agents = "MacLaunchAgentsFolder";
    /// `/Library/LaunchDaemons` (per-machine packages only)
    pub const launch_daemons = "MacLaunchDaemonsFolder";
    /// `/usr/local/bin` (per-machine packages only)
    pub const usr_local_bin = "MacUsrLocalBinFolder";
};

/// Standard actions that custom actions can be scheduled relative to.
pub const standard_action = struct {
    pub const find_related_products = "FindRelatedProducts";
    pub const app_search = "AppSearch";
    pub const launch_conditions = "LaunchConditions";
    pub const validate_product_id = "ValidateProductID";
    pub const cost_initialize = "CostInitialize";
    pub const file_cost = "FileCost";
    pub const cost_finalize = "CostFinalize";
    pub const migrate_feature_states = "MigrateFeatureStates";
    pub const execute_action = "ExecuteAction";
    pub const install_validate = "InstallValidate";
    pub const remove_existing_products = "RemoveExistingProducts";
    pub const install_initialize = "InstallInitialize";
    pub const process_components = "ProcessComponents";
    pub const unpublish_features = "UnpublishFeatures";
    pub const remove_registry_values = "RemoveRegistryValues";
    pub const remove_shortcuts = "RemoveShortcuts";
    pub const remove_environment_strings = "RemoveEnvironmentStrings";
    pub const remove_files = "RemoveFiles";
    pub const remove_folders = "RemoveFolders";
    pub const create_folders = "CreateFolders";
    pub const install_files = "InstallFiles";
    pub const create_shortcuts = "CreateShortcuts";
    pub const write_registry_values = "WriteRegistryValues";
    pub const write_environment_strings = "WriteEnvironmentStrings";
    pub const register_user = "RegisterUser";
    pub const register_product = "RegisterProduct";
    pub const publish_features = "PublishFeatures";
    pub const publish_product = "PublishProduct";
    pub const install_execute = "InstallExecute";
    pub const install_finalize = "InstallFinalize";
};

pub const SequenceTable = enum {
    InstallExecuteSequence,
    InstallUISequence,
    AdminExecuteSequence,
    AdminUISequence,
    AdvtExecuteSequence,
};

/// A Kompou installer definition. Only the product information is required.
pub const ProductDefinition = struct {
    /// The product identity shared by all installer targets.
    product: ProductInfo,
    /// Add/Remove Programs properties for Windows.
    arp: ?ArpInfo = null,
    /// Major upgrades are enabled by default and show an error on downgrade.
    major_upgrade: ?MajorUpgrade = null,
    /// Storage of files for the MSI target.
    media: ?MediaInfo = null,
    /// Directory IDs and their installation locations.
    directories: []const DirectorySpec = &.{},
    /// Features the user can choose during installation.
    features: []const FeatureSpec = &.{},
    /// Files and other resources grouped into installation units.
    components: []const ComponentSpec = &.{},
    /// Directories that `defineProduct` expands at build time.
    imports: []const DirectoryImport = &.{},
    /// Property table entries with string or numeric values. Identity properties
    /// such as ProductName and ProductVersion come from `product`.
    properties: []const Property = &.{},
    /// Public properties added to SecureCustomProperties and passed to the
    /// elevated part of the installation.
    secure_properties: []const []const u8 = &.{},
    /// Properties added to MsiHiddenProperties to keep their values out of the
    /// install log. Deferred script actions whose `data` references one of
    /// them hide their data too.
    hidden_properties: []const []const u8 = &.{},
    /// A failed MSI condition stops installation and displays its message.
    launch_conditions: []const LaunchCondition = &.{},
    /// AppSearch locators keyed by the uppercase property that receives each result.
    searches: []const SearchSpec = &.{},
    /// Icon table. Each ID ends in the file extension .ico, .exe or .dll (KOMPOU1081).
    icons: []const Icon = &.{},
    /// Binary table.
    binaries: []const Binary = &.{},
    /// Scripted custom actions keyed by action ID.
    custom_actions: []const ScriptCustomActionSpec = &.{},
    /// Programs to close before the installation changes their files.
    close_applications: []const CloseApplicationSpec = &.{},
    /// Extra sequence entries, e.g. for rows of the CustomAction table.
    sequences: Sequences = .{},
    /// Raw rows for existing MSI tables and definitions of custom tables.
    tables: TablesSpec = .{},
    /// Without a dialog set, the installer shows only the basic progress UI.
    ui: ?UiSpec = null,
    /// Files to sign and how to handle existing signatures. Signing only runs
    /// when `--signing` supplies the separate signing configuration and identity.
    signing: ?SigningPolicy = null,
    /// Package and disk image settings for the `pkg` and `dmg` targets. MSI ignores these.
    macos: ?MacosSpec = null,

    /// Encodes the definition as Kompou JSON. The caller owns the returned slice.
    /// Only absolute paths from `b.graph.cwdRelativePath` can be encoded directly.
    /// Directory imports and unresolved paths cause `error.UnresolvedPath`.
    /// `defineProduct` resolves both at build time.
    pub fn toJson(self: *const ProductDefinition, allocator: std.mem.Allocator) ![]u8 {
        return json.encode(allocator, self);
    }
};

/// Product identity and MSI summary information.
pub const ProductInfo = struct {
    /// ProductName. Also used as the macOS installer title.
    name: []const u8,
    /// Manufacturer property.
    manufacturer: []const u8,
    /// ProductVersion. Major and minor are 0 to 255, build is 0 to 65535.
    /// Windows Installer ignores a fourth field when comparing versions.
    version: ProductVersion,
    /// All releases of a product line share this GUID.
    upgrade_code: Guid,
    /// By default, Kompou derives ProductCode from the upgrade code, version, and platform.
    product_code: ?Guid = null,
    /// ProductLanguage (LCID). Defaults to the build culture, or 1033 for en-US.
    /// Without `--culture`, this selects the culture (1041 for ja-JP).
    language: ?u16 = null,
    /// MSI database code page. Defaults to the culture's ANSI code page
    /// (1252 for en-US, 932 for ja-JP).
    codepage: ?u16 = null,
    /// Installation scope. Defaults to `.per_machine`.
    scope: ?Scope = null,
    /// Platform in the MSI summary template. Defaults to `.x64`.
    platform: ?Platform = null,
    /// Supplies the summary comments when `comments` is omitted.
    description: ?[]const u8 = null,
    /// Comments in the MSI summary.
    comments: ?[]const u8 = null,
    /// Keywords in the MSI summary.
    keywords: ?[]const u8 = null,

    pub const Scope = enum {
        /// Install for all users with elevation (ALLUSERS=1).
        per_machine,
        /// Install under `%LOCALAPPDATA%\Programs` without elevation
        /// (ALLUSERS=2, MSIINSTALLPERUSER=1).
        per_user,
        /// Install for the current user by default. Select all users through
        /// the scope dialogs or MSIINSTALLPERUSER="" to request elevation.
        per_user_or_machine,
    };

    pub const Platform = enum {
        x64,
        x86,
        arm64,
    };
};

/// Add/Remove Programs entries (ARP* properties).
pub const ArpInfo = struct {
    contact: ?[]const u8 = null,
    help_link: ?[]const u8 = null,
    help_telephone: ?[]const u8 = null,
    about_link: ?[]const u8 = null,
    update_link: ?[]const u8 = null,
    comments: ?[]const u8 = null,
    readme: ?[]const u8 = null,
    /// ID of an entry in `icons` (ARPPRODUCTICON).
    icon: ?[]const u8 = null,
    /// ARPNOMODIFY. Default true, except with the `features`, `setup_type`
    /// and `scope` dialogs, whose maintenance pages add and remove features.
    no_modify: ?bool = null,
    no_repair: ?bool = null,
    no_remove: ?bool = null,
};

/// Major upgrades use the Upgrade table with FindRelatedProducts and
/// RemoveExistingProducts.
pub const MajorUpgrade = union(enum) {
    disabled,
    enabled: Options,

    pub const Options = struct {
        /// An older package replaces a newer version instead of refusing to
        /// install. Also for macOS packages.
        allow_downgrades: ?bool = null,
        allow_same_version_upgrades: ?bool = null,
        /// Default true.
        migrate_features: ?bool = null,
        /// LaunchCondition message shown when a newer version is installed.
        /// Defaults to "A newer version of [ProductName] is already installed."
        /// An empty string skips the check, allowing side-by-side installation.
        /// macOS also displays this message. Ignored when downgrades are allowed.
        downgrade_error_message: ?[]const u8 = null,
        /// Where RemoveExistingProducts runs. Default
        /// `.after_install_validate`.
        schedule: ?Schedule = null,
    };

    pub const Schedule = enum {
        after_install_validate,
        after_install_initialize,
        after_install_execute,
        after_install_finalize,
    };

    pub fn jsonWrite(major_upgrade: MajorUpgrade, e: *json.Emitter) json.Error!void {
        switch (major_upgrade) {
            .disabled => try e.jw.write(false),
            .enabled => |options| try e.value(options),
        }
    }
};

/// Media table. Controls where an MSI package stores the files it installs.
pub const MediaInfo = struct {
    /// Defaults to `.embedded`.
    layout: ?Layout = null,
    /// 8.3 cabinet name. Defaults to "product.cab". Kompou numbers multiple
    /// cabinets as "product1.cab", "product2.cab" and so on.
    cabinet: ?[]const u8 = null,
    /// Defaults to `.mszip`.
    compression: ?Compression = null,
    /// Start another cabinet before the uncompressed file data exceeds
    /// this many MB (1 to 2047). Defaults to 16 for embedded cabinets,
    /// built in parallel, and 512 for external cabinets.
    max_cabinet_size: ?u16 = null,
    /// Start another cabinet after this many files (1 to 65535).
    /// Defaults to 65535, the cabinet format's limit.
    max_cabinet_files: ?u16 = null,

    pub const Layout = enum {
        /// The MSI contains the cabinets, so the package is a single file (2 GB maximum).
        embedded,
        /// The cabinets ship next to the MSI, so distribution requires the entire
        /// directory. This layout supports packages larger than 2 GB.
        external,
        /// The files remain uncompressed in a directory tree next to the MSI.
        uncompressed,
    };

    pub const Compression = enum {
        /// Store files in cabinets without compression.
        none,
        mszip,
        /// Writing LZX cabinets requires Kompou on Windows.
        lzx,
    };
};

/// Directory table row.
pub const DirectorySpec = struct {
    id: []const u8,
    /// The ID of another directory or a constant from `win_dir` or `mac_dir`.
    parent: []const u8,
    /// Long folder name. "." is the same folder as the parent.
    name: []const u8,
    /// Explicit 8.3 name. Kompou generates one if omitted.
    short_name: ?[]const u8 = null,

    pub const json_key = "id";
};

/// Feature table row.
pub const FeatureSpec = struct {
    id: []const u8,
    /// Name in the feature tree. Defaults to the feature ID.
    title: ?[]const u8 = null,
    description: ?[]const u8 = null,
    /// Features at level 1 are installed by default (INSTALLLEVEL=1). Users can choose
    /// features at higher levels.
    level: ?u16 = null,
    /// The feature it is shown under in the tree, and installed only with.
    parent: ?[]const u8 = null,
    /// How the feature tree shows it. Default `.collapse`.
    display: ?Display = null,
    /// The user may leave it out. Default true.
    allow_absent: ?bool = null,
    /// The user may choose "install on first use". Default false.
    allow_advertise: ?bool = null,
    /// Uppercase ID of the directory the user can change.
    configurable_directory: ?[]const u8 = null,
    /// CostFinalize evaluates these conditions after AppSearch and applies the matching
    /// level. Level 0 hides and disables the feature. Restrict level 0 to first installs
    /// (`NOT Installed AND ...`) or the feature will also be skipped during uninstall.
    conditions: []const Condition = &.{},

    pub const json_key = "id";

    pub const Display = enum {
        expand,
        collapse,
        hidden,
    };

    pub const Condition = struct {
        level: u16,
        condition: []const u8,
    };
};

/// `defineProduct` creates one component per imported file and generates
/// subdirectories automatically. The destination directory is defined
/// separately in `ProductDefinition.directories`.
pub const DirectoryImport = struct {
    source: LazyPath,
    directory: []const u8,
    feature: []const u8,

    /// Start of the generated IDs. Defaults to the source folder name, or
    /// "files" for a generated root whose name may be a cache hash.
    /// Distinct prefixes prevent ID collisions when source folders share a name.
    prefix: ?[]const u8 = null,
    win64: ?bool = null,

    /// Glob patterns of files and folders to leave out, relative to `source`.
    /// `*` and `?` stay within a name, `**` crosses folders. A pattern without
    /// "/" matches names at any depth. Excluding a folder skips its contents.
    /// Matching is case-insensitive for ASCII.
    exclude: []const []const u8 = &.{},
    /// Only matching files are imported. An empty list matches none.
    include: ?[]const []const u8 = null,

    /// Attributes shared by all imported files.
    file: ?struct {
        vital: ?bool = null,
        read_only: ?bool = null,
        hidden: ?bool = null,
        system: ?bool = null,
        permissions: ?Sddl = null,
        font: ?FileSpec.Font = null,
    } = null,

    /// Attributes shared by all generated components.
    component: ?struct {
        condition: ?[]const u8 = null,
        permanent: ?bool = null,
        never_overwrite: ?bool = null,
        shared_dll_ref_count: ?bool = null,
        transitive: ?bool = null,
    } = null,

    /// Includes symbolic links without following them.
    include_symlinks: bool = true,

    pub fn jsonWrite(self: DirectoryImport, e: *json.Emitter) json.Error!void {
        if (e.paths == null) return error.UnresolvedPath;
        if (self.directory.len == 0 or self.feature.len == 0) return error.EmptyId;

        // The renderer receives each source separately as a directory argument.
        var options = self;
        if (self.prefix == null or self.prefix.?.len == 0) {
            const generated_root = self.source == .generated and self.source.generated.sub_path.len == 0;
            options.prefix = if (generated_root) "files" else null;
        }

        try e.jw.beginObject();
        try e.fields(options, "source");
        try e.jw.endObject();
    }
};

/// Component table row with the resources it owns.
///
/// A single-file component uses its file as the key path. For a component with
/// multiple resources, exactly one file or registry value has `key_path` set to true.
pub const ComponentSpec = struct {
    id: []const u8,
    /// A directory ID or a constant from `win_dir` or `mac_dir`.
    directory: []const u8,
    /// The feature that installs this component. When several features share a component,
    /// it stays installed until the last of them is removed.
    feature: ?[]const u8 = null,
    /// Additional features. Kompou combines this list with `feature`.
    features: []const []const u8 = &.{},
    /// Kompou derives ComponentId from the upgrade code and key path location by default.
    /// `.unmanaged` emits an explicit null GUID.
    guid: ?ComponentGuid = null,
    /// Component.Condition.
    condition: ?[]const u8 = null,
    /// Leave the component installed on uninstall (msidbComponentAttributesPermanent).
    permanent: ?bool = null,
    /// Keep an existing key path file or value (msidbComponentAttributesNeverOverwrite).
    never_overwrite: ?bool = null,
    /// Tracks the key path file's reference count in SharedDLLs
    /// (msidbComponentAttributesSharedDllRefCount).
    shared_dll_ref_count: ?bool = null,
    /// Reevaluate `condition` on repair and upgrade (msidbComponentAttributesTransitive).
    transitive: ?bool = null,
    /// Set msidbComponentAttributes64bit. Defaults to true for x64 and arm64
    /// packages unless the component is in a 32-bit folder.
    win64: ?bool = null,
    /// A single file to install. `files` supports per-file options.
    file: ?LazyPath = null,
    /// Installed files with their source paths and File table attributes.
    files: []const FileSpec = &.{},
    registry: []const RegistrySpec = &.{},
    /// RemoveRegistry entries for values or keys removed when the component is
    /// installed.
    remove_registry: []const RemoveRegistrySpec = &.{},
    shortcuts: []const ShortcutSpec = &.{},
    remove_files: []const RemoveFileSpec = &.{},
    /// CreateFolder entries for directories to create even when empty, with optional permissions.
    create_folders: []const CreateFolder = &.{},
    environment: []const EnvironmentSpec = &.{},
    /// The key path file is the service executable.
    services: []const ServiceSpec = &.{},
    /// IniFile table entries.
    ini_files: []const IniFileSpec = &.{},
    /// Extension, ProgId, Verb and MIME entries. The key path file opens the files.
    extensions: []const ExtensionSpec = &.{},
    /// The key path file is the COM server.
    classes: []const ClassSpec = &.{},
    /// The key path file is the .tlb, or the .dll or .exe that contains it.
    type_libs: []const TypeLibSpec = &.{},
    /// DuplicateFile entries that create copies of files in this package.
    duplicate_files: []const DuplicateFileSpec = &.{},
    /// MoveFiles entries that copy or move files already on the machine.
    move_files: []const MoveFileSpec = &.{},
    /// Windows Firewall rules applied by the Kompou custom action host.
    firewall: []const FirewallRuleSpec = &.{},
    /// Native actions that edit XML and JSON files.
    config_edits: []const ConfigEditSpec = &.{},
    /// Native actions that register tasks with Windows Task Scheduler.
    scheduled_tasks: []const ScheduledTaskSpec = &.{},

    pub const json_key = "id";
};

pub const ComponentGuid = union(enum) {
    /// Leave the component untracked by Windows Installer.
    unmanaged,
    value: Guid,

    pub fn jsonWrite(guid: ComponentGuid, e: *json.Emitter) json.Error!void {
        switch (guid) {
            .unmanaged => try e.jw.write(null),
            .value => |value| try e.string(value),
        }
    }
};

/// One File table row for a file in a component.
pub const FileSpec = struct {
    /// The file to install. macOS packages keep a symbolic link as a link.
    source: LazyPath,
    /// File table key. Defaults to the component ID for a single file,
    /// else "<component>.<name>".
    id: ?[]const u8 = null,
    /// Installed file name. Defaults to the source file name.
    name: ?[]const u8 = null,
    short_name: ?[]const u8 = null,
    /// Make this file the key path. Optional for a single-file component.
    key_path: ?bool = null,
    /// Fail the installation if the file cannot be installed (msidbFileAttributesVital).
    /// Defaults to true.
    vital: ?bool = null,
    read_only: ?bool = null,
    hidden: ?bool = null,
    system: ?bool = null,
    /// File permissions. The file inherits its folder's permissions by default.
    permissions: ?Sddl = null,
    /// Registers the font through the Font table and RegisterFonts. The component
    /// must install in `win_dir.fonts` in a per-machine package. TrueType and OpenType
    /// fonts use `.embedded_title`. For `.fon` files, `.title` is the Windows display name.
    font: ?Font = null,

    pub const Font = union(enum) {
        /// A TrueType or OpenType font, which names itself.
        embedded_title,
        /// Name Windows displays for another font (.fon).
        title: []const u8,

        pub fn jsonWrite(font: Font, e: *json.Emitter) json.Error!void {
            switch (font) {
                .embedded_title => try e.jw.write(true),
                .title => |title| {
                    try e.jw.beginObject();
                    try e.key("title");
                    try e.string(title);
                    try e.jw.endObject();
                },
            }
        }
    };
};

pub const RegistryRoot = enum {
    HKCR,
    HKCU,
    HKLM,
    HKU,
    /// HKLM for per-machine and HKCU for per-user installations.
    HKMU,
};

/// Registry table row.
pub const RegistrySpec = struct {
    id: ?[]const u8 = null,
    /// Default `.HKMU`.
    root: ?RegistryRoot = null,
    /// Key path without the root, e.g. "Software\\Example\\App".
    key: []const u8,
    /// A null name selects the key's default value. Operations on the key itself
    /// require a null name.
    name: ?[]const u8 = null,
    value: Value,
    key_path: ?bool = null,
    /// Permissions of the key.
    permissions: ?Sddl = null,

    pub const Value = union(enum) {
        string: []const u8,
        expand_string: []const u8,
        integer: i64,
        /// An integer given as formatted text, e.g. "[PORT]".
        integer_formatted: []const u8,
        /// Hex digits.
        binary: []const u8,
        multi_string: []const []const u8,
        create_key,
        create_and_remove_key,
        remove_key_on_uninstall,
    };

    pub fn jsonWrite(registry: RegistrySpec, e: *json.Emitter) json.Error!void {
        try e.jw.beginObject();
        try e.fields(registry, "value");

        switch (registry.value) {
            inline else => |payload, tag| {
                try e.key("type");
                try e.string(if (tag == .integer_formatted) "integer" else json.tagName(tag));
                if (@TypeOf(payload) != void) {
                    try e.key("value");
                    try e.value(payload);
                }
            },
        }

        try e.jw.endObject();
    }
};

/// A RemoveRegistry row deletes keys or values on installation, e.g.
/// values an older product wrote. What this package writes is removed on
/// uninstall without it.
pub const RemoveRegistrySpec = struct {
    id: ?[]const u8 = null,
    /// Defaults to `.HKMU`, which resolves to `.HKLM` for per-machine installations
    /// and `.HKCU` for per-user installations.
    root: ?RegistryRoot = null,
    /// Key path without the root, e.g. `Software\\Example\\Old`.
    key: []const u8,
    /// A null name deletes the key and all its subkeys. An empty name deletes only
    /// the key's default value.
    name: ?[]const u8 = null,
};

/// Shortcut table row (not advertised).
pub const ShortcutSpec = struct {
    id: ?[]const u8 = null,
    /// A directory ID or a constant from `win_dir`.
    directory: []const u8,
    /// Shortcut name without ".lnk".
    name: []const u8,
    short_name: ?[]const u8 = null,
    /// A file ID in this package or a formatted path such as `[INSTALLFOLDER]app.exe`.
    target: Target,
    arguments: ?[]const u8 = null,
    description: ?[]const u8 = null,
    /// ID of an entry in `icons`.
    icon: ?[]const u8 = null,
    icon_index: ?i16 = null,
    /// A directory ID or a constant from `win_dir`.
    working_directory: ?[]const u8 = null,
    /// Window state of the started program. Default `.normal`.
    show: ?Show = null,

    pub const Target = union(enum) {
        /// A file ID in this package.
        file: []const u8,
        /// A formatted path such as "[INSTALLFOLDER]app.exe".
        formatted: []const u8,

        pub fn jsonWrite(target: Target, e: *json.Emitter) json.Error!void {
            switch (target) {
                .file => |id| {
                    try e.jw.beginObject();
                    try e.key("file");
                    try e.string(id);
                    try e.jw.endObject();
                },
                .formatted => |text| try e.string(text),
            }
        }
    };

    pub const Show = enum {
        normal,
        maximized,
        minimized,
    };
};

/// RemoveFile table row.
pub const RemoveFileSpec = struct {
    id: ?[]const u8 = null,
    /// A directory ID or a constant from `win_dir`.
    directory: []const u8,
    /// File name or wildcard pattern. Omit to remove the directory itself.
    name: ?[]const u8 = null,
    /// When to remove it. Default `.uninstall`.
    on: ?On = null,

    pub const On = enum {
        install,
        uninstall,
        both,
    };
};

/// CreateFolder table row.
pub const CreateFolder = struct {
    /// A directory ID or a constant from `win_dir` or `mac_dir`.
    directory: []const u8,
    permissions: ?Sddl = null,
};

/// Environment table row.
pub const EnvironmentSpec = struct {
    id: ?[]const u8 = null,
    name: []const u8,
    value: []const u8,
    /// Use `.all` to replace, `.last` to append (`[~];value`) or `.first` to prepend (`value;[~]`).
    part: ?Part = null,
    /// Write a system variable, which requires a machine installation. Defaults to true
    /// only for `.per_machine`. Dual-purpose packages default to a user variable even
    /// when installed for everyone.
    system: ?bool = null,
    /// Removes the value again on uninstall. Default true.
    remove_on_uninstall: ?bool = null,

    pub const Part = enum {
        /// Replaces the value.
        all,
        /// Prepend using `value;[~]`.
        first,
        /// Append using `[~];value`.
        last,
    };
};

/// Where a ServiceControl event happens.
pub const ServiceEventScope = enum {
    none,
    install,
    uninstall,
    both,
};

/// ServiceInstall and ServiceControl rows. The service executable is the key
/// path file of the component. Per-machine packages only.
pub const ServiceSpec = struct {
    id: ?[]const u8 = null,
    /// Service name (ServiceInstall.Name).
    name: []const u8,
    /// Defaults to `name`.
    display_name: ?[]const u8 = null,
    description: ?[]const u8 = null,
    /// Default `.own_process`.
    type: ?Type = null,
    /// Default `.auto`. `.delayed_auto` adds an MsiServiceConfig row.
    start: ?Start = null,
    /// Default `.normal`.
    error_control: ?ErrorControl = null,
    /// Fails the installation if the service cannot be installed. Default
    /// false.
    vital: ?bool = null,
    /// Deprecated. SERVICE_INTERACTIVE_PROCESS has no effect since Windows Vista.
    /// Services cannot open windows on the user's desktop. Leave this unset.
    interactive: ?bool = null,
    /// StartName, e.g. "NT AUTHORITY\\LocalService". Defaults to LocalSystem.
    account: ?[]const u8 = null,
    /// Formatted password for `account`, e.g. "[SERVICE_PASSWORD]" with the
    /// property listed in `hidden_properties`.
    password: ?[]const u8 = null,
    /// Command-line arguments the service is started with.
    arguments: ?[]const u8 = null,
    /// Services or load-order groups that must start first.
    dependencies: []const []const u8 = &.{},
    /// Defaults to `.install` for automatic start, otherwise `.none`.
    start_on: ?ServiceEventScope = null,
    /// Default `.both`.
    stop_on: ?ServiceEventScope = null,
    /// Default `.uninstall`.
    remove_on: ?ServiceEventScope = null,
    /// Waits for the service to reach the requested state. Default true.
    wait: ?bool = null,
    /// Access rights for starting, stopping, or configuring the service
    /// (MsiLockPermissionsEx).
    permissions: ?Sddl = null,

    pub const Type = enum { own_process, share_process };

    pub const Start = enum {
        auto,
        demand,
        disabled,
        delayed_auto,
    };

    pub const ErrorControl = enum {
        ignore,
        normal,
        critical,
    };
};

/// An IniFile row adds one `key=value` line and removes it on uninstall.
pub const IniFileSpec = struct {
    id: ?[]const u8 = null,
    /// .ini file name, e.g. "settings.ini".
    file: []const u8,
    /// A directory ID or a constant from `win_dir`. Defaults to the component's directory.
    directory: ?[]const u8 = null,
    section: []const u8,
    key: []const u8,
    /// Formatted text, e.g. "[INSTALLFOLDER]".
    value: []const u8,
    /// Defaults to `.set` to add or replace a key. Use `.create` to set missing keys
    /// only, or `.add_tag` to append to a comma-separated list.
    action: ?Action = null,

    pub const Action = enum {
        /// Adds or replaces the line.
        set,
        /// Only if the key is missing.
        create,
        /// Appends to a comma-separated list.
        add_tag,
    };
};

/// A shell verb such as "open" or "print" in the Verb table.
pub const VerbSpec = struct {
    verb: []const u8,
    /// Menu text, e.g. "&Open".
    command: ?[]const u8 = null,
    /// Arguments passed to the key path file. Default "\"%1\"".
    argument: ?[]const u8 = null,
};

/// Extension rows with their ProgId, Verb and MIME rows. The key path file
/// of the component opens the files.
pub const ExtensionSpec = struct {
    /// Without the dot, e.g. "mydoc".
    extension: []const u8,
    /// A ProgID such as `Vendor.Document` is required for `description` and `icon`.
    prog_id: ?[]const u8 = null,
    description: ?[]const u8 = null,
    /// ID of an entry in `icons`.
    icon: ?[]const u8 = null,
    icon_index: ?i16 = null,
    /// MIME content type, e.g. "application/x-mydoc".
    content_type: ?[]const u8 = null,
    verbs: []const VerbSpec = &.{},
};

/// A DuplicateFile row creates an extra copy of a package file, removed again
/// on uninstall.
pub const DuplicateFileSpec = struct {
    id: ?[]const u8 = null,
    /// The original file ID or the ID of its single-file component.
    file: []const u8,
    /// A directory ID or a constant from `win_dir`. Defaults to the component's directory.
    directory: ?[]const u8 = null,
    /// Name of the copy. Defaults to the name of the original.
    name: ?[]const u8 = null,
    short_name: ?[]const u8 = null,
};

/// A MoveFile row copies or moves files already on the machine when
/// the component is installed, e.g. settings of an older version. Not undone
/// on uninstall.
pub const MoveFileSpec = struct {
    id: ?[]const u8 = null,
    /// A directory ID or a property that holds the source folder.
    source_folder: []const u8,
    /// File name or wildcard. `null` when `source_folder` holds the full
    /// path of one file.
    source_name: ?[]const u8 = null,
    /// A directory ID or a property that holds the destination folder.
    dest_folder: []const u8,
    /// New name. Wildcards are not supported. Defaults to the same name.
    dest_name: ?[]const u8 = null,
    /// Defaults to copying. Set to true to move the file and remove its source.
    move: ?bool = null,
};

/// A TypeLib row registers a type library in the component's key path file.
pub const TypeLibSpec = struct {
    /// The UUID of the `library` statement in the .idl.
    lib_id: Guid,
    /// "major.minor" as in the .idl's version(...) attribute. Default "1.0".
    version: ?[]const u8 = null,
    /// LCID of the library. Defaults to 0 (language neutral).
    language: ?u16 = null,
    description: ?[]const u8 = null,
    /// The library's help folder, specified by a directory ID or a constant from `win_dir`.
    help_directory: ?[]const u8 = null,
};

/// Class and ProgId rows for a COM class served by the key path
/// file of the component.
pub const ClassSpec = struct {
    clsid: Guid,
    /// Defaults to `.inproc_server32` for DLLs. EXE servers use `.local_server32`.
    context: ?Context = null,
    description: ?[]const u8 = null,
    /// Versioned ProgId, e.g. "Vendor.Object.1".
    prog_id: ?[]const u8 = null,
    /// Requires `prog_id`, e.g. "Vendor.Object".
    version_independent_prog_id: ?[]const u8 = null,
    /// In-process servers only. Omit to leave ThreadingModel unset.
    threading_model: ?ThreadingModel = null,
    /// Command-line argument for a local server.
    argument: ?[]const u8 = null,
    /// ID in `icons` for the class's DefaultIcon.
    icon: ?[]const u8 = null,
    icon_index: ?i16 = null,

    pub const Context = enum { inproc_server32, local_server32 };

    pub const ThreadingModel = enum {
        apartment,
        free,
        both,
        neutral,
    };
};

/// AppSearch sets a public property from the target machine before
/// costing. The property stays unset when nothing is found.
pub const SearchSpec = struct {
    /// The UPPERCASE property that is set.
    property: []const u8,
    locator: Locator,

    pub const json_key = "property";

    pub const Locator = union(enum) {
        /// RegLocator.
        registry: RegistryLocator,
        /// DrLocator finds an existing folder. The property becomes its
        /// path.
        directory: DirectoryLocator,
        /// Signature and DrLocator find a file below `path`. The property
        /// becomes its full path.
        file: FileLocator,

        pub const json_inline = true;
    };

    pub const RegistryLocator = struct {
        /// Default `.HKLM`.
        root: ?Root = null,
        key: []const u8,
        /// Omit the name to read the default value.
        name: ?[]const u8 = null,
        /// Default `.raw`.
        as: ?As = null,
        /// Searches the 64-bit registry view. Defaults to true for x64 and
        /// arm64 packages.
        win64: ?bool = null,

        /// Each search reads a single hive. HKMU is unavailable.
        pub const Root = enum {
            HKCR,
            HKCU,
            HKLM,
            HKU,
        };

        pub const As = enum {
            /// The value.
            raw,
            /// The value is a folder that must exist.
            directory,
        };
    };

    pub const DirectoryLocator = struct {
        path: []const u8,
        depth: ?u16 = null,
    };

    pub const FileLocator = struct {
        name: []const u8,
        path: []const u8,
        depth: ?u16 = null,
        min_version: ?[]const u8 = null,
        max_version: ?[]const u8 = null,
    };
};

/// A Windows Firewall rule, added when the component is installed and
/// removed with it. Requires a per-machine install. A dual-purpose package
/// skips the rule for a per-user install.
pub const FirewallRuleSpec = struct {
    /// Names the custom actions. Kompou derives this from the component by default.
    id: ?[]const u8 = null,
    /// Formatted name in Windows Defender Firewall. Rules of that
    /// name are replaced.
    name: []const u8,
    /// Formatted.
    description: ?[]const u8 = null,
    /// Formatted path of the program the rule applies to, e.g. "[#app.exe]". `null`
    /// for a port rule.
    program: ?[]const u8 = null,
    /// Formatted local ports, e.g. "8080", "80,443", "5000-5010" or "[PORT]".
    port: ?[]const u8 = null,
    /// Default `.tcp` with `port`, otherwise `.any`.
    protocol: ?Protocol = null,
    /// Default `.in`.
    direction: ?Direction = null,
    /// Default `.allow`.
    action: ?Action = null,
    /// Network profiles. Defaults to all.
    profiles: ?[]const Profile = null,
    /// Formatted address list, e.g. "LocalSubnet" or "10.0.0.0/8,192.168.1.1". Defaults to
    /// any.
    remote_addresses: ?[]const u8 = null,
    /// Group shown in the firewall console.
    group: ?[]const u8 = null,

    pub const Protocol = enum {
        tcp,
        udp,
        any,
    };

    pub const Direction = enum { in, out };
    pub const Action = enum { allow, block };

    pub const Profile = enum {
        domain,
        private,
        public,
    };
};

/// Set a value or remove a node in an XML or JSON file.
/// Applied after the files are installed, rolled back if the installation
/// fails, and undone on uninstall.
pub const ConfigEditSpec = struct {
    id: ?[]const u8 = null,
    /// Formatted path of the file, e.g. "[#appsettings.json]".
    file: []const u8,
    /// A .json extension selects JSON. Other extensions select XML. For a file reference
    /// such as `[#AppSettings]`, Kompou uses the installed file's name.
    format: ?Format = null,
    /// Literal XPath such as `/configuration/appSettings/add[@key='Port']/@value`, or
    /// JSON Pointer such as `/Logging/LogLevel/Default`. Missing JSON objects are created.
    /// For XML, only simple names, attribute equality predicates and attributes can be created.
    path: []const u8,
    /// Default `.set`.
    action: ?Action = null,
    /// XML text or JSON value to set. Strings are formatted.
    value: ?Value = null,
    /// How to write the JSON value. Defaults to the type of `value`.
    type: ?Type = null,
    /// XML namespace prefixes used in `path`, e.g. `x` for
    /// `http://schemas.microsoft.com/.NetConfiguration/v2.0`.
    namespaces: []const Namespace = &.{},
    /// Defaults to `.restore` to put back the previous value. Use `.keep` to retain the edit.
    on_uninstall: ?OnUninstall = null,

    pub const Format = enum { xml, json };
    pub const Action = enum { set, remove };

    pub const Type = enum {
        string,
        number,
        boolean,
        json,
    };

    pub const OnUninstall = enum {
        /// Puts back what was there before.
        restore,
        /// Leaves the edit.
        keep,
    };

    pub const Value = union(enum) {
        string: []const u8,
        integer: i64,
        float: f64,
        boolean: bool,

        pub fn jsonWrite(value: Value, e: *json.Emitter) json.Error!void {
            switch (value) {
                inline else => |payload| try e.value(payload),
            }
        }
    };

    pub const Namespace = struct {
        prefix: []const u8,
        uri: []const u8,

        pub const json_key = "prefix";
        pub const json_value = "uri";
    };
};

pub const DayOfWeek = enum {
    monday,
    tuesday,
    wednesday,
    thursday,
    friday,
    saturday,
    sunday,
};

/// When a task starts. `repeat` and `delay` are ISO 8601 durations such as
/// "PT1H".
pub const TaskTriggerSpec = union(enum) {
    daily: Daily,
    /// Repeat from `at` every `repeat` indefinitely on the specified days.
    weekly: Weekly,
    /// When a user signs in.
    logon: Delayed,
    /// When Windows starts. Not for tasks run as the installing user.
    boot: Delayed,

    pub const Daily = struct {
        /// "HH:MM", local time.
        at: []const u8,
        /// Interval in days (1 to 365). Defaults to 1.
        every: ?u16 = null,
        /// After `at`, the task starts again every `repeat`, without end.
        repeat: ?[]const u8 = null,
    };

    pub const Weekly = struct {
        /// "HH:MM", local time.
        at: []const u8,
        days: []const DayOfWeek,
        repeat: ?[]const u8 = null,
    };

    pub const Delayed = struct {
        delay: ?[]const u8 = null,
    };
};

/// A Task Scheduler task, registered when the component is installed and
/// deleted with it.
pub const ScheduledTaskSpec = struct {
    id: ?[]const u8 = null,
    /// Formatted task name.
    name: []const u8,
    /// Formatted task folder, e.g. "\\Vendor\\Product". Defaults to the root
    /// folder.
    folder: ?[]const u8 = null,
    /// Formatted.
    description: ?[]const u8 = null,
    /// Formatted path to the program, e.g. "[#updater.exe]".
    program: []const u8,
    /// Formatted.
    arguments: ?[]const u8 = null,
    /// Formatted.
    working_directory: ?[]const u8 = null,
    /// Defaults to `.system` for machine and dual-purpose packages. A dual-purpose package
    /// registers a system task only for a machine installation. User packages always run
    /// as `.installing_user`. Choose `.users` for any signed-in member of the Users group.
    run_as: ?RunAs = null,
    /// Runs with the highest privileges of the account. Default false.
    highest: ?bool = null,
    triggers: []const TaskTriggerSpec,
    /// Default true.
    enabled: ?bool = null,
    /// Hidden in the Task Scheduler console. Default false.
    hidden: ?bool = null,
    /// Runs as soon as possible after a missed start. Default true.
    start_when_available: ?bool = null,
    /// Also starts and keeps running on battery power. Default true.
    run_on_battery: ?bool = null,
    /// Stops the task after this ISO 8601 duration. Defaults to "PT72H".
    /// An empty string removes the limit.
    time_limit: ?[]const u8 = null,

    pub const RunAs = enum {
        system,
        local_service,
        network_service,
        /// Any signed-in user.
        users,
        installing_user,
    };
};

/// Send WM_CLOSE before replacing or removing a program's files to avoid a
/// restart. The program may prompt the user to save changes. With `terminate`
/// enabled, the process is ended after `timeout`.
pub const CloseApplicationSpec = struct {
    id: []const u8,
    /// A file name such as "app.exe" to match by process name, or a formatted full
    /// path ("[#app.exe]").
    target: []const u8,
    /// By default the action always runs. Use `Installed OR NOT REMOVE` to skip first installs.
    condition: ?[]const u8 = null,
    /// End the process if it does not close within `timeout`. Defaults to false.
    terminate: ?bool = null,
    /// Seconds to wait for the program to close. Default 10.
    timeout: ?u32 = null,

    pub const json_key = "id";
};

/// A row of the Property table.
pub const Property = struct {
    name: []const u8,
    value: Value,

    pub const Value = union(enum) {
        string: []const u8,
        number: i64,

        pub fn jsonWrite(self: Value, e: *json.Emitter) json.Error!void {
            switch (self) {
                inline else => |v| try e.value(v),
            }
        }
    };

    pub const json_key = "name";
    pub const json_value = "value";
};

/// The installation stops with `message` when `condition` is false.
pub const LaunchCondition = struct {
    condition: []const u8,
    message: []const u8,
};

pub const Icon = struct {
    id: []const u8,
    source: LazyPath,

    pub const json_key = "id";
    pub const json_value = "source";
};

pub const Binary = struct {
    id: []const u8,
    source: LazyPath,

    pub const json_key = "id";
    pub const json_value = "source";
};

/// An action runs before or after another action, or at a fixed sequence number.
/// Both `before` and `after` accept a custom action ID or a constant from `standard_action`.
pub const SequencePlacement = union(enum) {
    after: []const u8,
    before: []const u8,
    sequence: i16,

    pub const json_inline = true;
};

/// A custom action implemented in JavaScript or TypeScript and run by the
/// Kompou host DLL (QuickJS). Kompou warns when a standard table could
/// replace the script.
pub const ScriptCustomActionSpec = struct {
    id: []const u8,
    /// The default export of the script is the action. Kompou bundles it with
    /// esbuild when the installer is built.
    script: ?LazyPath = null,
    /// The script as bundled JavaScript, which needs no esbuild. A key of
    /// Kompou's JSON definitions only. When present, Kompou ignores `script`.
    code: ?[]const u8 = null,
    /// Defaults to `.immediate`. Deferred, rollback and commit actions run in the install
    /// script and only see `session.data`.
    execute: ?Execute = null,
    /// Defaults to true. Set to false to run a deferred action as LocalSystem.
    impersonate: ?bool = null,
    /// Continue if the script fails (msidbCustomActionTypeContinue).
    ignore_result: ?bool = null,
    /// Formatted text passed as CustomActionData, e.g. "[INSTALLFOLDER]".
    data: ?[]const u8 = null,
    /// Hide formatted CustomActionData from the install log (msidbCustomActionTypeHideTarget).
    /// Automatic when `data` refers to a hidden property. Only for deferred actions.
    hide_data: ?bool = null,
    /// Where to schedule the action. The default InstallExecuteSequence is required for
    /// deferred, rollback and commit actions (KOMPOU1307). Omitting the sequence leaves
    /// the action unscheduled (KOMPOU1306).
    sequence: []const Schedule = &.{},

    pub const json_key = "id";

    pub const Execute = enum {
        immediate,
        deferred,
        rollback,
        commit,
    };

    pub const Schedule = struct {
        /// Default `.InstallExecuteSequence`, the only table for deferred,
        /// rollback and commit actions.
        table: ?SequenceTable = null,
        at: SequencePlacement,
        condition: ?[]const u8 = null,
    };
};

/// An action and its placement in one of the sequence tables.
pub const SequenceEntrySpec = struct {
    action: []const u8,
    at: SequencePlacement,
    condition: ?[]const u8 = null,
};

pub const Sequences = struct {
    InstallExecuteSequence: []const SequenceEntrySpec = &.{},
    InstallUISequence: []const SequenceEntrySpec = &.{},
    AdminExecuteSequence: []const SequenceEntrySpec = &.{},
    AdminUISequence: []const SequenceEntrySpec = &.{},
    AdvtExecuteSequence: []const SequenceEntrySpec = &.{},
};

/// Rows for any table.
pub const TablesSpec = struct {
    /// Existing tables need only `name` and `rows`. New tables also require `columns`.
    custom: []const CustomTableSpec = &.{},

    pub fn jsonWrite(self: TablesSpec, e: *json.Emitter) json.Error!void {
        try e.jw.beginObject();
        for (self.custom, 0..) |custom, index| {
            for (self.custom[0..index]) |earlier| {
                if (std.mem.eql(u8, earlier.name, custom.name))
                    return error.DuplicateKey;
            }
            try e.key(custom.name);
            try custom.jsonWrite(e);
        }
        try e.jw.endObject();
    }
};

/// A table that the definition declares with `columns`, or rows for a table
/// that Kompou knows (no `columns`).
pub const CustomTableSpec = struct {
    name: []const u8,
    columns: []const Column = &.{},
    rows: []const Row = &.{},

    /// The cells of a row by column name. Columns left out are null.
    pub const Row = []const Field;
    pub const Field = struct { []const u8, Cell };

    pub const Cell = union(enum) {
        string: []const u8,
        integer: i32,
        null,
        /// The content of a binary column.
        file: LazyPath,

        pub fn jsonWrite(cell: Cell, e: *json.Emitter) json.Error!void {
            switch (cell) {
                .string => |string| try e.string(string),
                .integer => |integer| try e.jw.write(integer),
                .null => try e.jw.write(null),
                .file => |file| {
                    try e.jw.beginObject();
                    try e.key("file");
                    try e.value(file);
                    try e.jw.endObject();
                },
            }
        }
    };

    /// IDT column type. A lowercase letter indicates a required cell. Uppercase
    /// permits null. Types use s for strings, l for localizable strings, i2 and
    /// i4 for integers, and v0 for binary data. A trailing * marks a primary key.
    pub const Column = struct {
        name: []const u8,
        type: Type,
        nullable: bool = false,
        primary_key: bool = false,

        pub const Type = union(enum) {
            /// Maximum string length in characters. Use 0 for no limit.
            string: u16,
            /// A localizable string of at most this many characters.
            localizable: u16,
            int16,
            int32,
            /// A binary stream.
            binary,
        };

        /// Writes the IDT notation, such as "s72*" or "I4".
        pub fn format(column: Column, w: *std.Io.Writer) std.Io.Writer.Error!void {
            const letter: u8, const width: u16 = switch (column.type) {
                .string => |width| .{ 's', width },
                .localizable => |width| .{ 'l', width },
                .int16 => .{ 'i', 2 },
                .int32 => .{ 'i', 4 },
                .binary => .{ 'v', 0 },
            };
            try w.print("{c}{d}", .{
                if (column.nullable) std.ascii.toUpper(letter) else letter,
                width,
            });
            if (column.primary_key) try w.writeByte('*');
        }
    };

    pub fn jsonWrite(table: CustomTableSpec, e: *json.Emitter) json.Error!void {
        if (table.columns.len == 0) return writeRows(table.rows, e);
        try e.jw.beginObject();
        try e.key("columns");
        try e.jw.beginObject();
        for (table.columns, 0..) |column, index| {
            for (table.columns[0..index]) |earlier| {
                if (std.mem.eql(u8, earlier.name, column.name))
                    return error.DuplicateKey;
            }
            try e.key(column.name);
            var buffer: [8]u8 = undefined;
            try e.string(std.fmt.bufPrint(&buffer, "{f}", .{column}) catch unreachable);
        }
        try e.jw.endObject();
        if (table.rows.len != 0) {
            try e.key("rows");
            try writeRows(table.rows, e);
        }
        try e.jw.endObject();
    }

    /// Writes rows as an array of objects.
    fn writeRows(rows: []const Row, e: *json.Emitter) json.Error!void {
        try e.jw.beginArray();
        for (rows) |row| {
            try e.jw.beginObject();
            for (row, 0..) |field, index| {
                for (row[0..index]) |earlier| {
                    if (std.mem.eql(u8, earlier[0], field[0]))
                        return error.DuplicateKey;
                }
                try e.key(field[0]);
                try field[1].jsonWrite(e);
            }
            try e.jw.endObject();
        }
        try e.jw.endArray();
    }
};

/// All dialog sets include maintenance (change, repair, remove), resume,
/// files-in-use, disk space, cancel and error dialogs. Kompou warns about names
/// from before v0.4.1 (KOMPOU1212). This enum uses the current names.
pub const DialogSet = enum {
    /// Shows the welcome, progress, and finish pages. The welcome page includes
    /// the license if one is provided.
    simple,
    /// Shows the welcome, license, destination folder, ready, progress, and finish pages.
    folder,
    /// Shows the welcome, license, feature tree, ready, progress, and finish pages.
    features,
    /// After the welcome and license pages, the user chooses a typical, custom,
    /// or complete setup. The feature tree is optional and precedes the ready page.
    setup_type,
    /// Shows the welcome, license, scope, folder, feature tree, and ready pages.
    /// The scope page offers installation for the current user or everyone.
    /// Requires `ProductInfo.Scope.per_user_or_machine`.
    scope,
};

/// IDs of the built-in dialog texts.
pub const UiStringId = enum {
    Title,
    Back,
    Next,
    Cancel,
    Install,
    Change,
    Repair,
    Remove,
    Finish,
    OK,
    Yes,
    No,
    Abort,
    Retry,
    Ignore,
    Exit,
    Return,
    Browse,
    ChangeFolder,
    Up,
    NewFolder,
    Reset,
    DiskUsage,
    WelcomeTitle,
    WelcomeText,
    WelcomeInstallText,
    UpgradeText,
    PrepareText,
    ResumeTitle,
    ResumeText,
    LicenseTitle,
    LicenseDescription,
    LicenseAccept,
    WelcomeLicenseTitle,
    ScopeTitle,
    ScopeDescription,
    ScopePerUser,
    ScopePerUserText,
    ScopePerMachine,
    ScopePerMachineText,
    FolderTitle,
    FolderDescription,
    FolderLabel,
    BrowseTitle,
    BrowseDescription,
    BrowseLookIn,
    BrowseFolderName,
    SetupTypeTitle,
    SetupTypeDescription,
    Typical,
    TypicalText,
    Custom,
    CustomText,
    Complete,
    CompleteText,
    CustomizeTitle,
    CustomizeDescription,
    CustomizeText,
    CustomizeLocation,
    VerifyInstallTitle,
    VerifyInstallText,
    VerifyChangeTitle,
    VerifyChangeText,
    VerifyRepairTitle,
    VerifyRepairText,
    VerifyRemoveTitle,
    VerifyRemoveText,
    ProgressInstallingTitle,
    ProgressInstallingText,
    ProgressChangingTitle,
    ProgressChangingText,
    ProgressRepairingTitle,
    ProgressRepairingText,
    ProgressRemovingTitle,
    ProgressRemovingText,
    ProgressStatus,
    ExitTitle,
    ExitText,
    LaunchText,
    UserExitTitle,
    UserExitText,
    FatalErrorTitle,
    FatalErrorText,
    MaintenanceWelcomeText,
    MaintenanceWelcomeTextNoChange,
    MaintenanceTypeTitle,
    MaintenanceTypeDescription,
    MaintenanceChangeText,
    MaintenanceRepairText,
    MaintenanceRemoveText,
    CancelText,
    WaitForCostingText,
    DiskCostTitle,
    DiskCostDescription,
    DiskCostText,
    OutOfDiskTitle,
    OutOfDiskDescription,
    OutOfDiskText,
    OutOfRbDiskText,
    FilesInUseTitle,
    FilesInUseDescription,
    FilesInUseText,
    RMFilesInUseText,
    RMClose,
    RMDontClose,
};

/// Pages of the built-in sets that a page of your own can follow.
pub const ui_page_anchor = struct {
    pub const welcome = "WelcomeDlg";
    pub const welcome_license = "WelcomeLicenseDlg";
    pub const license = "LicenseDlg";
    pub const scope = "ScopeDlg";
    pub const folder = "FolderDlg";
    pub const customize = "CustomizeDlg";
};

/// Installer dialogs using the Dialog, Control and ControlEvent tables.
pub const UiSpec = struct {
    dialogs: DialogSet,
    /// Kompou accepts ASCII RTF and converts UTF-8 `.txt` and `.md` files to RTF.
    /// The license page is skipped when this field is omitted.
    license: ?LazyPath = null,
    /// Uppercase ID of the directory the user can change in the folder or scope dialogs.
    /// Defaults to INSTALLFOLDER or the only top-level directory.
    install_directory: ?[]const u8 = null,
    /// 493 x 58 .bmp shown at the top of inner pages. Kompou generates it by default.
    banner_bitmap: ?LazyPath = null,
    /// 493 x 312 .bmp behind the welcome and finish pages. Text starts 180
    /// px from the left. Generated when omitted.
    dialog_bitmap: ?LazyPath = null,
    /// Defaults to the strings file's font, then Tahoma 8 or MS UI Gothic 9 for Japanese.
    font: ?Font = null,
    /// Finish-page checkbox that launches an installed .exe directly or opens another file
    /// with its default application.
    launch: ?Launch = null,
    /// Formatted text for the finish page, e.g. "[ProductName] is ready."
    exit_text: ?[]const u8 = null,
    /// Overrides formatted text by ID. `{\KompouUI_Font_Title}` selects the title style.
    /// Kompou includes English and Japanese text. Other languages use `strings/<culture>.json`.
    strings: []const String = &.{},
    /// Custom pages keyed by dialog ID. Controls are laid out from top to bottom.
    /// User input goes into public properties added to SecureCustomProperties, so it
    /// reaches the installation.
    pages: []const Page = &.{},

    pub const Font = struct {
        face: []const u8,
        size: ?u16 = null,
    };

    pub const Launch = struct {
        /// The file ID or the ID of a single-file component.
        file: []const u8,
        /// Defaults to LaunchText ("&Start [ProductName]" in English).
        text: ?[]const u8 = null,
        /// Command-line arguments (.exe only).
        arguments: ?[]const u8 = null,
        /// Initially checked. Default true.
        checked: ?bool = null,
    };

    pub const String = struct {
        id: UiStringId,
        text: []const u8,

        pub const json_key = "id";
        pub const json_value = "text";
    };

    pub const Page = struct {
        /// Dialog ID, e.g. "ServerDlg".
        id: []const u8,
        /// Insert after a page from `ui_page_anchor` or an earlier custom page. Defaults to
        /// before the ready page, or last in the simple set, where the last page
        /// gets the Install button. Pages cannot follow SetupTypeDlg.
        after: ?[]const u8 = null,
        /// Formatted banner title.
        title: []const u8,
        /// Banner text under the title.
        description: ?[]const u8 = null,
        /// About 170 dialog units fit, roughly six labeled edit boxes.
        /// User input is stored in properties with uppercase names.
        controls: []const Control,
        /// Next (or Install) is enabled only while this condition is true.
        next_condition: ?[]const u8 = null,

        pub const json_key = "id";
    };

    pub const Control = union(enum) {
        /// Static text displays `&` literally.
        text: struct {
            text: []const u8,
            /// Height follows the text by default.
            lines: ?u16 = null,
        },
        edit: struct {
            property: []const u8,
            /// Shown above the box. `&` marks the access key.
            label: ?[]const u8 = null,
            /// The initial value can also be set in `properties`.
            value: ?[]const u8 = null,
            /// Masks the text and keeps the value out of the log (MsiHiddenProperties).
            password: ?bool = null,
            /// Most characters the user can type. Defaults to 0 (unlimited).
            max_length: ?u32 = null,
        },
        /// Sets the property to "1" when checked and leaves it unset otherwise.
        check_box: struct {
            property: []const u8,
            text: []const u8,
            checked: ?bool = null,
        },
        /// Radio buttons, one per choice. Defaults to the first choice.
        radio_buttons: struct {
            property: []const u8,
            value: ?[]const u8 = null,
            choices: []const Choice,
        },
        /// A drop-down list. Defaults to the first choice.
        combo_box: struct {
            property: []const u8,
            label: ?[]const u8 = null,
            value: ?[]const u8 = null,
            choices: []const Choice,
        },

        pub const json_tag = "type";
    };

    pub const Choice = struct {
        value: []const u8,
        /// Defaults to the value.
        text: ?[]const u8 = null,
    };
};

/// Kompou signs copies of installed files and Binary table DLLs, leaving inputs
/// unchanged. It detects PE files by their headers and includes .ps1, .psm1,
/// .psd1, .vbs and .wsf scripts. Signing `.js` files requires a match in `include`.
pub const SigningPolicy = struct {
    /// Description in the signature, shown by UAC for the package. Defaults to the product name.
    description: ?[]const u8 = null,
    /// A URL with more information, stored in the signature.
    url: ?[]const u8 = null,
    /// Globs for files that Kompou skips by default, such as `.js` files.
    /// Patterns are relative to the definition and support `*`, `?`, and `**`.
    /// A pattern without `/` matches file names in any directory.
    include: []const []const u8 = &.{},
    /// Glob patterns for source files that must never be signed, such as vendor-signed binaries.
    exclude: []const []const u8 = &.{},
    /// Defaults to `.skip`, which preserves the existing signature.
    already_signed: ?AlreadySigned = null,
    /// Record the signer certificate for external cabinets so Windows
    /// Installer refuses a cabinet that was changed. Default true.
    verify_external_cabinets: ?bool = null,

    pub const AlreadySigned = enum {
        /// Keeps the existing signature.
        skip,
        /// Replaces the signature. Unavailable for kernel-mode drivers.
        replace,
        /// Adds Kompou's signature alongside the existing one.
        append,
    };
};

/// Package and disk image settings for `--target pkg` and `--target dmg`.
/// Windows Installer builds ignore this section.
pub const MacosSpec = struct {
    pkg: ?MacPkgSpec = null,
    dmg: ?MacDmgSpec = null,
};

/// PackageInfo and Distribution settings. Each feature becomes a component
/// package and a choice in the installer. `product.scope` selects the whole
/// computer, the user's home directory or a choice of either.
pub const MacPkgSpec = struct {
    /// Required reverse-DNS prefix, e.g. `com.example.synth`. Each package uses this
    /// prefix followed by a dot and the lowercase feature ID. Keep the prefix stable
    /// across upgrades because macOS stores the installation receipts under these IDs.
    identifier: ?[]const u8 = null,
    /// One to four numbers separated by ".". Defaults to the product version.
    version: ?[]const u8 = null,
    /// The processors the product runs on. Defaults to both.
    host_architectures: []const HostArchitecture = &.{},
    /// The oldest macOS the product installs on, e.g. "13.0".
    minimum_system_version: ?[]const u8 = null,
    /// Installer pages accept .txt, .rtf or .html files.
    welcome: ?LazyPath = null,
    readme: ?LazyPath = null,
    /// The license the user accepts. Defaults to `UiSpec.license`.
    license: ?LazyPath = null,
    conclusion: ?LazyPath = null,
    /// A picture shown behind the pages.
    background: ?LazyPath = null,
    /// Executable files run before and after the files are installed.
    preinstall: ?LazyPath = null,
    postinstall: ?LazyPath = null,
    /// Replaces the locations of macOS folders.
    install_locations: []const InstallLocation = &.{},
    /// Maps feature IDs from earlier releases to their replacements. If an old feature is
    /// installed, the upgrade selects its replacements and removes the old feature.
    previous_features: []const PreviousFeature = &.{},
    /// By default, Kompou writes `Uninstall <name>.pkg` beside the package or inside
    /// the disk image. It removes the files installed by this package.
    /// `.disabled` omits the uninstaller.
    uninstaller: ?Uninstaller = null,

    pub const HostArchitecture = enum { arm64, x86_64 };

    pub const InstallLocation = struct {
        /// A constant from `mac_dir`.
        folder: []const u8,
        /// Absolute path.
        path: []const u8,

        pub const json_key = "folder";
        pub const json_value = "path";
    };

    pub const PreviousFeature = struct {
        /// The feature ID in the earlier release.
        id: []const u8,
        /// Replacement feature IDs in this release. An empty list means the feature
        /// was removed without a replacement.
        features: []const []const u8,

        pub const json_key = "id";
        pub const json_value = "features";
    };

    pub const Uninstaller = union(enum) {
        disabled,
        enabled: Options,

        pub const Options = struct {
            /// Run this executable with the arguments of `postinstall` to undo
            /// changes made by the script and product. If it fails, the
            /// uninstaller leaves all files in place.
            script: ?LazyPath = null,
        };

        pub fn jsonWrite(uninstaller: Uninstaller, e: *json.Emitter) json.Error!void {
            switch (uninstaller) {
                .disabled => try e.jw.write(false),
                .enabled => |options| try e.value(options),
            }
        }
    };
};

/// The UDZO disk image containing the installer package and its uninstaller.
pub const MacDmgSpec = struct {
    /// Defaults to the product name.
    volume_name: ?[]const u8 = null,
    /// Picture for the Finder window. Stored in the hidden `.background` directory on the volume.
    background: ?LazyPath = null,
    /// The size of the Finder window in points. Defaults to the size of a PNG
    /// background in pixels, else 640 x 400.
    window: ?Window = null,
    /// Finder icon size in points (16 to 512).
    /// Default 128.
    icon_size: ?u16 = null,

    pub const Window = struct {
        /// 100 to 10000.
        width: u16,
        /// 100 to 10000.
        height: u16,
    };
};

const testing = std.testing;

fn expectEncoded(expected: []const u8, v: anytype) !void {
    const actual = try json.encode(testing.allocator, v);
    defer testing.allocator.free(actual);
    try testing.expectEqualStrings(expected, actual);
}

fn lazy(comptime path: []const u8) LazyPath {
    // Standalone tests have no build graph. Mirror b.graph.cwdRelativePath().
    return .{ .relative = .{ .base = .cwd, .sub_path = "/src/" ++ path } };
}

test "ProductInfo uses Kompou keys and leaves defaults unset" {
    var product: ProductInfo = .{
        .name = "Test_App",
        .manufacturer = "Example",
        .version = "1.0.0",
        .upgrade_code = "upgrade",
    };
    try expectEncoded(
        \\{"name":"Test_App","manufacturer":"Example","version":"1.0.0","upgradeCode":"upgrade"}
    , product);

    product.product_code = "product";
    product.language = 1041;
    product.codepage = 932;
    product.scope = .per_user_or_machine;
    product.platform = .arm64;
    try expectEncoded(
        \\{"name":"Test_App","manufacturer":"Example","version":"1.0.0","upgradeCode":"upgrade","productCode":"product","language":1041,"codepage":932,"scope":"perUserOrMachine","platform":"arm64"}
    , product);
}

test "MediaInfo preserves cabinet names and limits" {
    try expectEncoded("{}", MediaInfo{});
    try expectEncoded(
        \\{"layout":"external","cabinet":"test_app.cab","compression":"mszip","maxCabinetSize":512,"maxCabinetFiles":65535}
    , MediaInfo{
        .layout = .external,
        .cabinet = "test_app.cab",
        .compression = .mszip,
        .max_cabinet_size = 512,
        .max_cabinet_files = 65535,
    });
}

test "major upgrade" {
    const S = struct { major_upgrade: ?MajorUpgrade = null };
    try expectEncoded("{}", S{});
    try expectEncoded("{\"majorUpgrade\":false}", S{ .major_upgrade = .disabled });
    try expectEncoded("{\"majorUpgrade\":{}}", S{ .major_upgrade = .{ .enabled = .{} } });
    try expectEncoded(
        \\{"majorUpgrade":{"allowDowngrades":true,"downgradeErrorMessage":"","schedule":"afterInstallExecute"}}
    , S{ .major_upgrade = .{ .enabled = .{
        .allow_downgrades = true,
        .downgrade_error_message = "",
        .schedule = .after_install_execute,
    } } });
}

test "component" {
    const components: []const ComponentSpec = &.{
        .{
            .id = "App",
            .directory = "INSTALLFOLDER",
            .feature = "Main",
            .files = &.{.{ .source = lazy("app.exe") }},
        },
        .{
            .id = "Shared",
            .directory = win_dir.common_files_64,
            .features = &.{ "Main", "Docs" },
            .guid = .{ .value = "{6C2DC2EB-BABD-4B3E-93A1-592C3F15FD96}" },
            .shared_dll_ref_count = true,
            .files = &.{
                .{
                    .source = lazy("a.dll"),
                    .key_path = true,
                    .font = .embedded_title,
                },
                .{
                    .source = lazy("b.fon"),
                    .name = "B.fon",
                    .font = .{ .title = "B" },
                },
            },
        },
        .{
            .id = "Empty",
            .directory = "DATA",
            .guid = .unmanaged,
            .create_folders = &.{
                .{ .directory = "DATA" },
                .{ .directory = "LOGS", .permissions = "D:(A;OICI;FA;;;SY)" },
            },
        },
    };
    try expectEncoded(
        \\{"App":{"directory":"INSTALLFOLDER","feature":"Main","files":[{"source":"/src/app.exe"}]},
    ++
        \\"Shared":{"directory":"CommonFiles64Folder","features":["Main","Docs"],"guid":"{6C2DC2EB-BABD-4B3E-93A1-592C3F15FD96}","sharedDllRefCount":true,
    ++
        \\"files":[{"source":"/src/a.dll","keyPath":true,"font":true},{"source":"/src/b.fon","name":"B.fon","font":{"title":"B"}}]},
    ++
        \\"Empty":{"directory":"DATA","guid":null,"createFolders":[{"directory":"DATA"},{"directory":"LOGS","permissions":"D:(A;OICI;FA;;;SY)"}]}}
    , components);
}

test "registry" {
    const rows: []const RegistrySpec = &.{
        .{ .key = "Software\\X", .value = .{ .string = "v" } },
        .{
            .root = .HKLM,
            .key = "k",
            .name = "n",
            .value = .{ .expand_string = "%TEMP%" },
            .key_path = true,
        },
        .{ .key = "k", .name = "i", .value = .{ .integer = -1 } },
        .{ .key = "k", .name = "f", .value = .{ .integer_formatted = "[PORT]" } },
        .{ .key = "k", .name = "b", .value = .{ .binary = "0A0B" } },
        .{ .key = "k", .name = "m", .value = .{ .multi_string = &.{ "a", "b" } } },
        .{
            .id = "Key",
            .key = "k",
            .value = .create_and_remove_key,
            .permissions = "D:",
        },
        .{ .key = "k", .value = .remove_key_on_uninstall },
        .{ .key = "k", .value = .create_key },
    };
    try expectEncoded(
        \\[{"key":"Software\\X","type":"string","value":"v"},
    ++
        \\{"root":"HKLM","key":"k","name":"n","keyPath":true,"type":"expandString","value":"%TEMP%"},
    ++
        \\{"key":"k","name":"i","type":"integer","value":-1},
    ++
        \\{"key":"k","name":"f","type":"integer","value":"[PORT]"},
    ++
        \\{"key":"k","name":"b","type":"binary","value":"0A0B"},
    ++
        \\{"key":"k","name":"m","type":"multiString","value":["a","b"]},
    ++
        \\{"id":"Key","key":"k","permissions":"D:","type":"createAndRemoveKey"},
    ++
        \\{"key":"k","type":"removeKeyOnUninstall"},
    ++
        \\{"key":"k","type":"createKey"}]
    , rows);

    try expectEncoded(
        \\[{"key":"k"},{"root":"HKCU","key":"k","name":""}]
    , @as([]const RemoveRegistrySpec, &.{
        .{ .key = "k" },
        .{
            .root = .HKCU,
            .key = "k",
            .name = "",
        },
    }));
}

test "component resources" {
    try expectEncoded(
        \\{"directory":"ProgramMenuFolder","name":"App","target":{"file":"App"},"iconIndex":-2,"show":"maximized"}
    , ShortcutSpec{
        .directory = "ProgramMenuFolder",
        .name = "App",
        .target = .{ .file = "App" },
        .icon_index = -2,
        .show = .maximized,
    });
    try expectEncoded(
        \\{"directory":"D","name":"n","target":"[INSTALLFOLDER]app.exe"}
    , ShortcutSpec{
        .directory = "D",
        .name = "n",
        .target = .{ .formatted = "[INSTALLFOLDER]app.exe" },
    });
    try expectEncoded(
        \\{"name":"svc","type":"shareProcess","start":"delayedAuto","errorControl":"critical","dependencies":["a"],"startOn":"both","stopOn":"none"}
    , ServiceSpec{
        .name = "svc",
        .type = .share_process,
        .start = .delayed_auto,
        .error_control = .critical,
        .dependencies = &.{"a"},
        .start_on = .both,
        .stop_on = .none,
    });
    try expectEncoded(
        \\{"file":"s.ini","section":"s","key":"k","value":"v","action":"addTag"}
    , IniFileSpec{
        .file = "s.ini",
        .section = "s",
        .key = "k",
        .value = "v",
        .action = .add_tag,
    });
    try expectEncoded(
        \\{"extension":"doc","progId":"V.Doc","contentType":"a/b","verbs":[{"verb":"open","command":"&Open"}]}
    , ExtensionSpec{
        .extension = "doc",
        .prog_id = "V.Doc",
        .content_type = "a/b",
        .verbs = &.{.{ .verb = "open", .command = "&Open" }},
    });
    try expectEncoded(
        \\{"clsid":"{C}","context":"localServer32","versionIndependentProgId":"V.O","threadingModel":"both"}
    , ClassSpec{
        .clsid = "{C}",
        .context = .local_server32,
        .version_independent_prog_id = "V.O",
        .threading_model = .both,
    });
    try expectEncoded(
        \\{"libId":"{L}","version":"2.1","helpDirectory":"HELP"}
    , TypeLibSpec{
        .lib_id = "{L}",
        .version = "2.1",
        .help_directory = "HELP",
    });
    try expectEncoded(
        \\{"sourceFolder":"OLDDIR","sourceName":"*.cfg","destFolder":"INSTALLFOLDER","move":true}
    , MoveFileSpec{
        .source_folder = "OLDDIR",
        .source_name = "*.cfg",
        .dest_folder = "INSTALLFOLDER",
        .move = true,
    });
    try expectEncoded(
        \\{"name":"PATH","value":"[INSTALLFOLDER]","part":"last","system":false,"removeOnUninstall":true}
    , EnvironmentSpec{
        .name = "PATH",
        .value = "[INSTALLFOLDER]",
        .part = .last,
        .system = false,
        .remove_on_uninstall = true,
    });
}

test "native actions" {
    try expectEncoded(
        \\{"name":"App","port":"8080","protocol":"udp","direction":"out","action":"block","profiles":["domain","private"]}
    , FirewallRuleSpec{
        .name = "App",
        .port = "8080",
        .protocol = .udp,
        .direction = .out,
        .action = .block,
        .profiles = &.{ .domain, .private },
    });
    try expectEncoded("{\"name\":\"n\",\"profiles\":[]}", FirewallRuleSpec{
        .name = "n",
        .profiles = &.{},
    });
    try expectEncoded(
        \\[{"file":"a.json","path":"/a","value":"s"},{"file":"a.json","path":"/b","value":3,"type":"number"},
    ++
        \\{"file":"a.json","path":"/c","value":true},{"file":"a.json","path":"/d","value":1.5},
    ++
        \\{"file":"a.config","format":"xml","path":"/x:a","action":"remove","namespaces":{"x":"urn:x"},"onUninstall":"keep"}]
    , @as([]const ConfigEditSpec, &.{
        .{ .file = "a.json", .path = "/a", .value = .{ .string = "s" } },
        .{ .file = "a.json", .path = "/b", .value = .{ .integer = 3 }, .type = .number },
        .{ .file = "a.json", .path = "/c", .value = .{ .boolean = true } },
        .{ .file = "a.json", .path = "/d", .value = .{ .float = 1.5 } },
        .{
            .file = "a.config",
            .format = .xml,
            .path = "/x:a",
            .action = .remove,
            .namespaces = &.{.{ .prefix = "x", .uri = "urn:x" }},
            .on_uninstall = .keep,
        },
    }));
    try expectEncoded(
        \\{"name":"t","program":"[#u.exe]","runAs":"networkService","triggers":[{"daily":{"at":"03:00","every":2}},{"weekly":{"at":"04:00","days":["monday","sunday"],"repeat":"PT1H"}},{"logon":{}},{"boot":{"delay":"PT1M"}}],"timeLimit":""}
    , ScheduledTaskSpec{
        .name = "t",
        .program = "[#u.exe]",
        .run_as = .network_service,
        .triggers = &.{
            .{ .daily = .{ .at = "03:00", .every = 2 } },
            .{ .weekly = .{
                .at = "04:00",
                .days = &.{ .monday, .sunday },
                .repeat = "PT1H",
            } },
            .{ .logon = .{} },
            .{ .boot = .{ .delay = "PT1M" } },
        },
        .time_limit = "",
    });
    try expectEncoded(
        \\{"A":{"target":"app.exe","terminate":true,"timeout":5}}
    , @as([]const CloseApplicationSpec, &.{.{
        .id = "A",
        .target = "app.exe",
        .terminate = true,
        .timeout = 5,
    }}));
}

test "searches" {
    try expectEncoded(
        \\{"OLD":{"registry":{"root":"HKCU","key":"k","name":"n","as":"directory","win64":false}},"DIR":{"directory":{"path":"[OLD]","depth":2}},"EXE":{"file":{"name":"a.exe","path":"[DIR]","minVersion":"1.0"}}}
    , @as([]const SearchSpec, &.{
        .{
            .property = "OLD",
            .locator = .{ .registry = .{
                .root = .HKCU,
                .key = "k",
                .name = "n",
                .as = .directory,
                .win64 = false,
            } },
        },
        .{
            .property = "DIR",
            .locator = .{ .directory = .{ .path = "[OLD]", .depth = 2 } },
        },
        .{
            .property = "EXE",
            .locator = .{ .file = .{
                .name = "a.exe",
                .path = "[DIR]",
                .min_version = "1.0",
            } },
        },
    }));
}

test "custom actions and sequences" {
    try expectEncoded(
        \\{"Check":{"script":"/src/ca/check.ts","sequence":[{"table":"InstallUISequence","after":"CostFinalize","condition":"NOT Installed"},{"before":"InstallFiles"}]},"Record":{"code":"x","execute":"deferred","impersonate":false,"ignoreResult":true,"data":"[INSTALLFOLDER]","hideData":true,"sequence":[{"sequence":4001}]}}
    , @as([]const ScriptCustomActionSpec, &.{
        .{
            .id = "Check",
            .script = lazy("ca/check.ts"),
            .sequence = &.{
                .{
                    .table = .InstallUISequence,
                    .at = .{ .after = standard_action.cost_finalize },
                    .condition = "NOT Installed",
                },
                .{ .at = .{ .before = standard_action.install_files } },
            },
        },
        .{
            .id = "Record",
            .code = "x",
            .execute = .deferred,
            .impersonate = false,
            .ignore_result = true,
            .data = "[INSTALLFOLDER]",
            .hide_data = true,
            .sequence = &.{.{ .at = .{ .sequence = 4001 } }},
        },
    }));
    try expectEncoded(
        \\{"InstallExecuteSequence":[{"action":"A","after":"InstallFiles"}],"AdminUISequence":[{"action":"B","sequence":-1,"condition":"C"}]}
    , Sequences{
        .InstallExecuteSequence = &.{.{ .action = "A", .at = .{ .after = "InstallFiles" } }},
        .AdminUISequence = &.{.{
            .action = "B",
            .at = .{ .sequence = -1 },
            .condition = "C",
        }},
    });
}

test "raw rows and custom table definitions" {
    try expectEncoded(
        \\{"Config":{"columns":{"Key":"s72*","Value":"S255","Count":"I4","Blob":"V0","Text":"l0"},"rows":[{"Key":"a","Value":"b"},{"Key":"c","Value":null,"Count":3,"Blob":{"file":"/src/c.bin"}}]},"Registry":[{"Registry":"r"}]}
    , TablesSpec{
        .custom = &.{
            .{
                .name = "Config",
                .columns = &.{
                    .{ .name = "Key", .type = .{ .string = 72 }, .primary_key = true },
                    .{ .name = "Value", .type = .{ .string = 255 }, .nullable = true },
                    .{ .name = "Count", .type = .int32, .nullable = true },
                    .{ .name = "Blob", .type = .binary, .nullable = true },
                    .{ .name = "Text", .type = .{ .localizable = 0 } },
                },
                .rows = &.{
                    &.{ .{ "Key", .{ .string = "a" } }, .{ "Value", .{ .string = "b" } } },
                    &.{
                        .{ "Key", .{ .string = "c" } },
                        .{ "Value", .null },
                        .{ "Count", .{ .integer = 3 } },
                        .{ "Blob", .{ .file = lazy("c.bin") } },
                    },
                },
            },
            .{ .name = "Registry", .rows = &.{&.{.{ "Registry", .{ .string = "r" } }}} },
        },
    });

    try testing.expectError(error.DuplicateKey, json.encode(testing.allocator, TablesSpec{
        .custom = &.{ .{ .name = "Config" }, .{ .name = "Config" } },
    }));
}

test "user interface" {
    try expectEncoded(
        \\{"dialogs":"setupType","license":"/src/license.rtf","installDirectory":"INSTALLFOLDER","font":{"face":"Segoe UI","size":9},"launch":{"file":"App","checked":false},"exitText":"Done","strings":{"WelcomeTitle":"Hi","OK":"Fine"},"pages":{"ServerDlg":{"after":"LicenseDlg","title":"Server","controls":[{"type":"text","text":"Enter","lines":2},{"type":"edit","property":"SERVER","label":"&Server:","password":true,"maxLength":64},{"type":"checkBox","property":"TLS","text":"Use TLS","checked":true},{"type":"radioButtons","property":"MODE","choices":[{"value":"a","text":"&A"},{"value":"b"}]},{"type":"comboBox","property":"REGION","label":"Region","value":"eu","choices":[{"value":"eu"}]}],"nextCondition":"SERVER <> \"\""}}}
    , UiSpec{
        .dialogs = .setup_type,
        .license = lazy("license.rtf"),
        .install_directory = "INSTALLFOLDER",
        .font = .{ .face = "Segoe UI", .size = 9 },
        .launch = .{ .file = "App", .checked = false },
        .exit_text = "Done",
        .strings = &.{ .{ .id = .WelcomeTitle, .text = "Hi" }, .{ .id = .OK, .text = "Fine" } },
        .pages = &.{.{
            .id = "ServerDlg",
            .after = ui_page_anchor.license,
            .title = "Server",
            .controls = &.{
                .{ .text = .{ .text = "Enter", .lines = 2 } },
                .{ .edit = .{
                    .property = "SERVER",
                    .label = "&Server:",
                    .password = true,
                    .max_length = 64,
                } },
                .{ .check_box = .{
                    .property = "TLS",
                    .text = "Use TLS",
                    .checked = true,
                } },
                .{ .radio_buttons = .{
                    .property = "MODE",
                    .choices = &.{
                        .{ .value = "a", .text = "&A" },
                        .{ .value = "b" },
                    },
                } },
                .{ .combo_box = .{
                    .property = "REGION",
                    .label = "Region",
                    .value = "eu",
                    .choices = &.{.{ .value = "eu" }},
                } },
            },
            .next_condition = "SERVER <> \"\"",
        }},
    });
}

test "macOS and signing" {
    try expectEncoded(
        \\{"pkg":{"identifier":"com.example.synth","hostArchitectures":["arm64","x86_64"],"minimumSystemVersion":"13.0","welcome":"/src/welcome.txt","postinstall":"/src/post.sh","installLocations":{"MacVST3Folder":"/tmp/VST3"},"previousFeatures":{"Old":["New"],"Gone":[]},"uninstaller":{"script":"/src/undo.sh"}},"dmg":{"volumeName":"Synth","window":{"width":640,"height":400},"iconSize":96}}
    , MacosSpec{
        .pkg = .{
            .identifier = "com.example.synth",
            .host_architectures = &.{ .arm64, .x86_64 },
            .minimum_system_version = "13.0",
            .welcome = lazy("welcome.txt"),
            .postinstall = lazy("post.sh"),
            .install_locations = &.{.{ .folder = mac_dir.vst3, .path = "/tmp/VST3" }},
            .previous_features = &.{
                .{ .id = "Old", .features = &.{"New"} },
                .{ .id = "Gone", .features = &.{} },
            },
            .uninstaller = .{ .enabled = .{ .script = lazy("undo.sh") } },
        },
        .dmg = .{
            .volume_name = "Synth",
            .window = .{ .width = 640, .height = 400 },
            .icon_size = 96,
        },
    });
    try expectEncoded("{\"pkg\":{\"uninstaller\":false}}", MacosSpec{
        .pkg = .{ .uninstaller = .disabled },
    });
    try expectEncoded("{\"pkg\":{\"uninstaller\":{}}}", MacosSpec{
        .pkg = .{ .uninstaller = .{ .enabled = .{} } },
    });
    try expectEncoded(
        \\{"description":"d","include":["**/*.js"],"alreadySigned":"append","verifyExternalCabinets":false}
    , SigningPolicy{
        .description = "d",
        .include = &.{"**/*.js"},
        .already_signed = .append,
        .verify_external_cabinets = false,
    });
}

const test_product: ProductInfo = .{
    .name = "Test",
    .manufacturer = "Example",
    .version = "1.0.0",
    .upgrade_code = "{13E65304-AC69-4C09-A3CF-4C5F4A899E10}",
};

test "ProductDefinition maps IDs and preserves property and column names" {
    const product: ProductDefinition = .{
        .product = test_product,
        .directories = &.{.{
            .id = "MY_DIR",
            .parent = win_dir.program_files_64,
            .name = "Test",
        }},
        .features = &.{.{ .id = "Main", .allow_absent = false }},
        .components = &.{.{
            .id = "App",
            .directory = "MY_DIR",
            .feature = "Main",
            .file = lazy("app.exe"),
        }},
        .properties = &.{
            .{ .name = "INSTALLLEVEL", .value = .{ .number = 3 } },
            .{ .name = "MY_PROPERTY", .value = .{ .string = "A_B" } },
        },
        .tables = .{ .custom = &.{.{
            .name = "FeatureComponents",
            .rows = &.{&.{
                .{ "Feature_", .{ .string = "Extra" } },
                .{ "Component_", .{ .string = "App" } },
            }},
        }} },
    };
    const actual = try product.toJson(testing.allocator);
    defer testing.allocator.free(actual);
    try testing.expectEqualStrings(
        \\{"product":{"name":"Test","manufacturer":"Example","version":"1.0.0","upgradeCode":"{13E65304-AC69-4C09-A3CF-4C5F4A899E10}"},"directories":{"MY_DIR":{"parent":"ProgramFiles64Folder","name":"Test"}},"features":{"Main":{"allowAbsent":false}},"components":{"App":{"directory":"MY_DIR","feature":"Main","file":"/src/app.exe"}},"properties":{"INSTALLLEVEL":3,"MY_PROPERTY":"A_B"},"tables":{"FeatureComponents":[{"Feature_":"Extra","Component_":"App"}]}}
    , actual);
}

test "toJson preserves definition errors" {
    var product: ProductDefinition = .{
        .product = test_product,
        .features = &.{ .{ .id = "Main" }, .{ .id = "Main" } },
    };
    try testing.expectError(error.DuplicateKey, product.toJson(testing.allocator));

    product.features = &.{.{ .id = "" }};
    try testing.expectError(error.EmptyId, product.toJson(testing.allocator));

    product.features = &.{};
    product.components = &.{.{
        .id = "App",
        .directory = "App",
        .file = LazyPath.zig_exe,
    }};
    try testing.expectError(error.UnresolvedPath, product.toJson(testing.allocator));

    product.components = &.{};
    product.icons = &.{.{ .id = "app.ico", .source = LazyPath.cache_root }};
    try testing.expectError(error.UnresolvedPath, product.toJson(testing.allocator));

    product.icons = &.{};
    product.imports = &.{.{
        .source = lazy("bundle"),
        .directory = "App",
        .feature = "Main",
    }};
    try testing.expectError(error.UnresolvedPath, product.toJson(testing.allocator));
}

test "directory imports extend explicit components and keep only folders with matching files" {
    var mem = std.heap.ArenaAllocator.init(testing.allocator);
    defer mem.deinit();
    const arena = mem.allocator();

    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    const io = testing.io;

    try tmp.dir.createDirPath(io, "Contents/MacOS");
    try tmp.dir.createDirPath(io, "Contents/Resources");
    try tmp.dir.createDirPath(io, "tests");
    for ([_][]const u8{
        "Contents/MacOS/App",
        "Contents/Resources/log.txt",
        "tests/App",
        "Info.plist",
    }) |path|
        try tmp.dir.writeFile(io, .{ .sub_path = path, .data = "" });

    const source = try tmp.dir.realPathFileAlloc(io, ".", arena);
    const product: ProductDefinition = .{
        .product = test_product,
        .directories = &.{.{
            .id = "Bundle",
            .parent = mac_dir.vst3,
            .name = "Test.vst3",
        }},
        .components = &.{.{
            .id = "Manual",
            .directory = "Bundle",
            .file = lazy("manual.pdf"),
        }},
        .imports = &.{.{
            .source = LazyPath.cache_root,
            .directory = "Bundle",
            .feature = "Main",
            .prefix = "Plug",
            .include = &.{ "App", "*.plist" },
            .exclude = &.{"tests"},
            .win64 = false,
            .file = .{ .read_only = true },
            .component = .{ .never_overwrite = true },
        }},
    };

    var paths: std.ArrayList(LazyPath) = .empty;
    const template = try json.encodeWithPaths(arena, &product, &paths);
    try testing.expectEqual(0, paths.items.len);

    const result = try @import("directory.zig").expand(arena, io, template, &.{source});
    const doc = (try std.json.parseFromSliceLeaky(std.json.Value, arena, result, .{})).object;
    try testing.expect(!doc.contains("imports"));

    const dirs = doc.get("directories").?.object;
    try testing.expectEqual(3, dirs.count());
    try testing.expectEqualStrings(
        "Bundle",
        dirs.get("Plug_dir_Contents").?.object.get("parent").?.string,
    );

    const mac = dirs.get("Plug_dir_Contents_MacOS").?.object;
    try testing.expectEqualStrings("Plug_dir_Contents", mac.get("parent").?.string);
    try testing.expectEqualStrings("MacOS", mac.get("name").?.string);

    const components = doc.get("components").?.object;
    try testing.expectEqual(3, components.count());
    try testing.expectEqualStrings(
        "/src/manual.pdf",
        components.get("Manual").?.object.get("file").?.string,
    );
    try testing.expectEqualStrings(
        "Bundle",
        components.get("Plug_Info.plist").?.object.get("directory").?.string,
    );

    const app = components.get("Plug_Contents_MacOS_App").?.object;
    try testing.expectEqualStrings("Plug_dir_Contents_MacOS", app.get("directory").?.string);
    try testing.expectEqualStrings("Main", app.get("feature").?.string);
    try testing.expect(!app.get("win64").?.bool);
    try testing.expect(app.get("neverOverwrite").?.bool);

    const file = app.get("files").?.array.items[0].object;
    try testing.expect(file.get("readOnly").?.bool);
    try testing.expectEqualStrings(
        try std.Io.Dir.path.join(arena, &.{ source, "Contents", "MacOS", "App" }),
        file.get("source").?.string,
    );
}
