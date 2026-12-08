# Blender startup: enable the MCP addon so its server auto-starts.
import addon_utils
import bpy

addon_utils.enable("blender_mcp", default_set=True, persistent=True)
bpy.ops.wm.save_userpref()
