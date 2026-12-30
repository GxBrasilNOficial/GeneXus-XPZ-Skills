using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Text;
using Artech.Architecture.Common.Objects;
using Artech.MsBuild.Common;
using Artech.Udm.Framework;
using Microsoft.Build.Framework;

namespace GeneXusXpzSkills.MsBuildTasks
{
    public class ListChangedObjectsTask : ArtechTask
    {
        public string LastUpdateInicio { get; set; }
        public string LastUpdateFim { get; set; }
        public string TimestampInicio { get; set; }
        public string TimestampFim { get; set; }
        public string Type { get; set; }
        public string Module { get; set; }
        public string Pattern { get; set; }

        [Required]
        public string OutputJsonPath { get; set; }

        public override bool Execute()
        {
            var stopwatch = Stopwatch.StartNew();
            try
            {
                if (this.KB == null)
                {
                    Log.LogError("ListChangedObjectsTask: this.KB is null. Ensure OpenKnowledgeBase ran before this task.");
                    return false;
                }

                if (string.IsNullOrWhiteSpace(this.OutputJsonPath))
                {
                    Log.LogError("ListChangedObjectsTask: OutputJsonPath is required.");
                    return false;
                }

                DateTimeOffset? luStart;
                DateTimeOffset? luEnd;
                DateTimeOffset? tsStart;
                DateTimeOffset? tsEnd;

                if (!TryParseRfc3339WithOffset("LastUpdateInicio", this.LastUpdateInicio, out luStart) ||
                    !TryParseRfc3339WithOffset("LastUpdateFim", this.LastUpdateFim, out luEnd) ||
                    !TryParseRfc3339WithOffset("TimestampInicio", this.TimestampInicio, out tsStart) ||
                    !TryParseRfc3339WithOffset("TimestampFim", this.TimestampFim, out tsEnd))
                {
                    return false;
                }

                if (luStart.HasValue && luEnd.HasValue && luStart.Value > luEnd.Value)
                {
                    Log.LogError("ListChangedObjectsTask: Inverted LastUpdate window (LastUpdateInicio > LastUpdateFim).");
                    return false;
                }

                if (tsStart.HasValue && tsEnd.HasValue && tsStart.Value > tsEnd.Value)
                {
                    Log.LogError("ListChangedObjectsTask: Inverted Timestamp window (TimestampInicio > TimestampFim).");
                    return false;
                }

                bool hasLuFilter = luStart.HasValue || luEnd.HasValue;
                bool hasTsFilter = tsStart.HasValue || tsEnd.HasValue;
                DateTime? luStartUtc = luStart.HasValue ? (DateTime?)luStart.Value.UtcDateTime : null;
                DateTime? luEndUtc = luEnd.HasValue ? (DateTime?)luEnd.Value.UtcDateTime : null;
                DateTime? tsStartUtc = tsStart.HasValue ? (DateTime?)tsStart.Value.UtcDateTime : null;
                DateTime? tsEndUtc = tsEnd.HasValue ? (DateTime?)tsEnd.Value.UtcDateTime : null;

                string typeFilter = string.IsNullOrWhiteSpace(this.Type) ? null : this.Type.Trim();
                Guid typeFilterGuid = Guid.Empty;
                bool hasTypeFilterGuid = typeFilter != null && Guid.TryParse(typeFilter, out typeFilterGuid);

                string moduleFilter = string.IsNullOrWhiteSpace(this.Module) ? null : this.Module.Trim();
                Guid moduleFilterGuid = Guid.Empty;
                bool hasModuleFilterGuid = moduleFilter != null && Guid.TryParse(moduleFilter, out moduleFilterGuid);

                string patternFilter = string.IsNullOrWhiteSpace(this.Pattern) ? null : this.Pattern.Trim();

                var designModel = this.KB.DesignModel;
                if (designModel == null)
                {
                    Log.LogError("ListChangedObjectsTask: KB.DesignModel is null.");
                    return false;
                }

                var kbVersion = designModel.KBVersion;
                var kbEnv = designModel.Environment;
                var kbName = this.KB.Name ?? string.Empty;
                var kbGuid = this.KB.Guid.ToString("D");
                var versionGuid = kbVersion != null ? kbVersion.Guid.ToString("D") : designModel.Guid.ToString("D");
                var activeVersion = kbVersion != null ? (kbVersion.Name ?? string.Empty) : (designModel.Name ?? string.Empty);
                var activeEnvironment = kbEnv != null ? (kbEnv.TargetName ?? string.Empty) : string.Empty;

                var matched = new List<ObjectRecord>();
                int totalScanned = 0;
                int lastUpdateMinValueCount = 0;
                int lastUpdateUtcCount = 0;
                int timestampUtcCount = 0;
                int invalidKindCount = 0;

                IEnumerable<KBObject> objectsToScan;
                if (tsStartUtc.HasValue)
                {
                    var filteredObjects = new List<KBObject>();
                    foreach (EntityKey key in designModel.Objects.GetKeys(tsStartUtc.Value))
                    {
                        KBObject candidate = designModel.Objects.Get(key);
                        if (candidate != null)
                        {
                            filteredObjects.Add(candidate);
                        }
                    }
                    objectsToScan = filteredObjects;
                }
                else
                {
                    objectsToScan = designModel.Objects.GetAll();
                }

                foreach (KBObject obj in objectsToScan)
                {
                    totalScanned++;

                    DateTime lu = obj.LastUpdate;
                    DateTime ts = obj.Timestamp;

                    if (!IsValidDateKind(lu))
                    {
                        Log.LogError(
                            "ListChangedObjectsTask: Unexpected LastUpdate.Kind '{0}' (ticks={1}) for {2}:{3} ({4}).",
                            lu.Kind, lu.Ticks, obj.TypeDescriptor != null ? obj.TypeDescriptor.Name : "?", obj.Name, obj.Guid);
                        invalidKindCount++;
                        continue;
                    }

                    if (!IsValidDateKind(ts))
                    {
                        Log.LogError(
                            "ListChangedObjectsTask: Unexpected Timestamp.Kind '{0}' (ticks={1}) for {2}:{3} ({4}).",
                            ts.Kind, ts.Ticks, obj.TypeDescriptor != null ? obj.TypeDescriptor.Name : "?", obj.Name, obj.Guid);
                        invalidKindCount++;
                        continue;
                    }

                    if (lu.Ticks == 0) lastUpdateMinValueCount++;
                    else if (lu.Kind == DateTimeKind.Utc) lastUpdateUtcCount++;

                    if (ts.Kind == DateTimeKind.Utc) timestampUtcCount++;

                    // Date filtering (AND when both pairs are specified)
                    if (hasLuFilter)
                    {
                        if (lu.Ticks == 0)
                        {
                            continue;
                        }
                        if (luStartUtc.HasValue && lu < luStartUtc.Value)
                        {
                            continue;
                        }
                        if (luEndUtc.HasValue && lu > luEndUtc.Value)
                        {
                            continue;
                        }
                    }

                    if (hasTsFilter)
                    {
                        if (tsStartUtc.HasValue && ts < tsStartUtc.Value)
                        {
                            continue;
                        }
                        if (tsEndUtc.HasValue && ts > tsEndUtc.Value)
                        {
                            continue;
                        }
                    }

                    string sdkTypeName = obj.TypeDescriptor != null ? (obj.TypeDescriptor.Name ?? string.Empty) : string.Empty;
                    string typeGuidStr = obj.Type.ToString("D");

                    if (typeFilter != null)
                    {
                        bool typeMatch = hasTypeFilterGuid
                            ? (obj.Type == typeFilterGuid)
                            : sdkTypeName.Equals(typeFilter, StringComparison.OrdinalIgnoreCase);
                        if (!typeMatch)
                        {
                            continue;
                        }
                    }

                    string moduleName = string.Empty;
                    string moduleQualified = string.Empty;
                    Guid moduleGuid = Guid.Empty;
                    string moduleGuidStr = string.Empty;
                    try
                    {
                        var mod = obj.Module;
                        if (mod != null)
                        {
                            moduleName = mod.Name ?? string.Empty;
                            moduleQualified = mod.QualifiedName != null ? mod.QualifiedName.ToString() : moduleName;
                            moduleGuid = mod.Guid;
                            moduleGuidStr = moduleGuid.ToString("D");
                        }
                    }
                    catch
                    {
                        // Ignore module resolution error on virtual/special objects
                    }

                    if (moduleFilter != null)
                    {
                        bool modMatch = hasModuleFilterGuid
                            ? (moduleGuid == moduleFilterGuid)
                            : (moduleName.Equals(moduleFilter, StringComparison.OrdinalIgnoreCase) ||
                               moduleQualified.Equals(moduleFilter, StringComparison.OrdinalIgnoreCase));
                        if (!modMatch)
                        {
                            continue;
                        }
                    }

                    string objName = obj.Name ?? string.Empty;
                    if (patternFilter != null)
                    {
                        if (objName.IndexOf(patternFilter, StringComparison.OrdinalIgnoreCase) < 0)
                        {
                            continue;
                        }
                    }

                    string qualifiedName = objName;
                    try
                    {
                        if (obj.QualifiedName != null)
                        {
                            qualifiedName = obj.QualifiedName.ToString();
                        }
                    }
                    catch
                    {
                        qualifiedName = objName;
                    }

                    string userName = string.Empty;
                    try
                    {
                        userName = obj.User != null ? (obj.User.Name ?? string.Empty) : string.Empty;
                    }
                    catch
                    {
                        userName = string.Empty;
                    }

                    matched.Add(new ObjectRecord
                    {
                        Name = objName,
                        QualifiedName = qualifiedName,
                        Guid = obj.Guid.ToString("D"),
                        TypeGuid = typeGuidStr,
                        SdkTypeName = sdkTypeName,
                        Module = moduleQualified,
                        ModuleGuid = moduleGuidStr,
                        LastUpdate = FormatDateTime(lu),
                        LastUpdateKind = lu.Kind.ToString(),
                        Timestamp = FormatDateTime(ts),
                        TimestampKind = ts.Kind.ToString(),
                        UserName = userName
                    });
                }

                if (invalidKindCount > 0)
                {
                    Log.LogError("ListChangedObjectsTask: Aborting due to {0} object(s) with unexpected DateTime.Kind.", invalidKindCount);
                    return false;
                }

                stopwatch.Stop();

                var sb = new StringBuilder(4096);
                sb.Append("{\n");
                sb.AppendFormat("  \"schemaVersion\": 1,\n");
                sb.AppendFormat("  \"kind\": \"gx-kb-list-objects\",\n");
                sb.AppendFormat("  \"kbName\": {0},\n", JsonString(kbName));
                sb.AppendFormat("  \"kbGuid\": {0},\n", JsonString(kbGuid));
                sb.AppendFormat("  \"versionGuid\": {0},\n", JsonString(versionGuid));
                sb.AppendFormat("  \"activeVersion\": {0},\n", JsonString(activeVersion));
                sb.AppendFormat("  \"activeEnvironment\": {0},\n", JsonString(activeEnvironment));
                sb.Append("  \"filters\": {\n");
                sb.AppendFormat("    \"lastUpdateInicio\": {0},\n", JsonNullableString(this.LastUpdateInicio));
                sb.AppendFormat("    \"lastUpdateFim\": {0},\n", JsonNullableString(this.LastUpdateFim));
                sb.AppendFormat("    \"timestampInicio\": {0},\n", JsonNullableString(this.TimestampInicio));
                sb.AppendFormat("    \"timestampFim\": {0},\n", JsonNullableString(this.TimestampFim));
                sb.AppendFormat("    \"type\": {0},\n", JsonNullableString(typeFilter));
                sb.AppendFormat("    \"module\": {0},\n", JsonNullableString(moduleFilter));
                sb.AppendFormat("    \"pattern\": {0}\n", JsonNullableString(patternFilter));
                sb.Append("  },\n");
                sb.Append("  \"counts\": {\n");
                sb.AppendFormat("    \"totalScanned\": {0},\n", totalScanned);
                sb.AppendFormat("    \"matched\": {0},\n", matched.Count);
                sb.AppendFormat("    \"lastUpdateMinValueCount\": {0},\n", lastUpdateMinValueCount);
                sb.AppendFormat("    \"lastUpdateUtcCount\": {0},\n", lastUpdateUtcCount);
                sb.AppendFormat("    \"timestampUtcCount\": {0},\n", timestampUtcCount);
                sb.AppendFormat("    \"scanDurationMs\": {0}\n", stopwatch.ElapsedMilliseconds);
                sb.Append("  },\n");
                sb.Append("  \"objects\": [");

                for (int i = 0; i < matched.Count; i++)
                {
                    var item = matched[i];
                    if (i > 0) sb.Append(",");
                    sb.Append("\n    {\n");
                    sb.AppendFormat("      \"name\": {0},\n", JsonString(item.Name));
                    sb.AppendFormat("      \"qualifiedName\": {0},\n", JsonString(item.QualifiedName));
                    sb.AppendFormat("      \"guid\": {0},\n", JsonString(item.Guid));
                    sb.AppendFormat("      \"typeGuid\": {0},\n", JsonString(item.TypeGuid));
                    sb.AppendFormat("      \"sdkTypeName\": {0},\n", JsonString(item.SdkTypeName));
                    sb.AppendFormat("      \"module\": {0},\n", JsonString(item.Module));
                    sb.AppendFormat("      \"moduleGuid\": {0},\n", JsonString(item.ModuleGuid));
                    sb.AppendFormat("      \"lastUpdate\": {0},\n", JsonString(item.LastUpdate));
                    sb.AppendFormat("      \"lastUpdateKind\": {0},\n", JsonString(item.LastUpdateKind));
                    sb.AppendFormat("      \"timestamp\": {0},\n", JsonString(item.Timestamp));
                    sb.AppendFormat("      \"timestampKind\": {0},\n", JsonString(item.TimestampKind));
                    sb.AppendFormat("      \"userName\": {0}\n", JsonString(item.UserName));
                    sb.Append("    }");
                }

                if (matched.Count > 0) sb.Append("\n  ");
                sb.Append("]\n}\n");

                string fullOut = Path.GetFullPath(this.OutputJsonPath);
                string parentDir = Path.GetDirectoryName(fullOut);
                if (!string.IsNullOrEmpty(parentDir) && !Directory.Exists(parentDir))
                {
                    Directory.CreateDirectory(parentDir);
                }

                string tempPath = fullOut + ".tmp." + Guid.NewGuid().ToString("N");
                var utf8NoBom = new UTF8Encoding(false);
                File.WriteAllText(tempPath, sb.ToString(), utf8NoBom);
                if (File.Exists(fullOut))
                {
                    File.Replace(tempPath, fullOut, null);
                }
                else
                {
                    File.Move(tempPath, fullOut);
                }

                Log.LogMessage(MessageImportance.Normal,
                    "ListChangedObjectsTask: scanned={0}, matched={1}, durationMs={2}, output={3}",
                    totalScanned, matched.Count, stopwatch.ElapsedMilliseconds, fullOut);
                return true;
            }
            catch (Exception ex)
            {
                Log.LogErrorFromException(ex, true);
                return false;
            }
        }

        private static bool IsValidDateKind(DateTime dt)
        {
            if (dt.Kind == DateTimeKind.Utc) return true;
            if (dt.Kind == DateTimeKind.Unspecified && dt.Ticks == 0) return true;
            return false;
        }

        private bool TryParseRfc3339WithOffset(string paramName, string raw, out DateTimeOffset? result)
        {
            result = null;
            if (string.IsNullOrWhiteSpace(raw))
            {
                return true;
            }

            string trimmed = raw.Trim();
            // Require explicit timezone offset: ends with Z/z or +HH:MM / -HH:MM
            bool hasOffset = trimmed.EndsWith("Z", StringComparison.OrdinalIgnoreCase);
            if (!hasOffset && trimmed.Length >= 6)
            {
                int tailStart = trimmed.Length - 6;
                char sign = trimmed[tailStart];
                if ((sign == '+' || sign == '-') && trimmed[tailStart + 3] == ':')
                {
                    hasOffset = true;
                }
            }

            if (!hasOffset)
            {
                Log.LogError("ListChangedObjectsTask: Parameter '{0}' must be RFC 3339 with explicit timezone offset (e.g. '2026-12-29T00:00:00Z' or '2026-12-28T21:00:00-03:00'). Value='{1}'.", paramName, trimmed);
                return false;
            }

            DateTimeOffset parsed;
            if (!DateTimeOffset.TryParse(trimmed, CultureInfo.InvariantCulture, DateTimeStyles.RoundtripKind, out parsed))
            {
                Log.LogError("ListChangedObjectsTask: Parameter '{0}' could not be parsed as RFC 3339 DateTimeOffset. Value='{1}'.", paramName, trimmed);
                return false;
            }

            result = parsed;
            return true;
        }

        private static string FormatDateTime(DateTime dt)
        {
            if (dt.Ticks == 0)
            {
                return "0001-01-01T00:00:00.0000000";
            }
            return dt.ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fffffffZ", CultureInfo.InvariantCulture);
        }

        private static string JsonNullableString(string value)
        {
            if (value == null) return "null";
            return JsonString(value);
        }

        private static string JsonString(string value)
        {
            if (value == null) return "\"\"";
            var sb = new StringBuilder(value.Length + 2);
            sb.Append('"');
            for (int i = 0; i < value.Length; i++)
            {
                char c = value[i];
                switch (c)
                {
                    case '"': sb.Append("\\\""); break;
                    case '\\': sb.Append("\\\\"); break;
                    case '\b': sb.Append("\\b"); break;
                    case '\f': sb.Append("\\f"); break;
                    case '\n': sb.Append("\\n"); break;
                    case '\r': sb.Append("\\r"); break;
                    case '\t': sb.Append("\\t"); break;
                    default:
                        if (c < 32)
                        {
                            sb.AppendFormat("\\u{0:x4}", (int)c);
                        }
                        else
                        {
                            sb.Append(c);
                        }
                        break;
                }
            }
            sb.Append('"');
            return sb.ToString();
        }

        private sealed class ObjectRecord
        {
            public string Name;
            public string QualifiedName;
            public string Guid;
            public string TypeGuid;
            public string SdkTypeName;
            public string Module;
            public string ModuleGuid;
            public string LastUpdate;
            public string LastUpdateKind;
            public string Timestamp;
            public string TimestampKind;
            public string UserName;
        }
    }
}
