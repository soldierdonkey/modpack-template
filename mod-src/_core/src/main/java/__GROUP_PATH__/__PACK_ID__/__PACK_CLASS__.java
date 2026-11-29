package __GROUP__.__PACK_ID__;

import __GROUP__.__PACK_ID__.remote.DevRcon;
import com.mojang.logging.LogUtils;
import net.minecraftforge.api.distmarker.Dist;
import net.minecraftforge.common.MinecraftForge;
import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.fml.loading.FMLEnvironment;
import org.slf4j.Logger;

/**
 * __PACK_NAME__ core: shared code the other __PACK_NAME__ mods and the modpack datapacks build on, and
 * run-pack's single-player command listener. See docs/features/core.md.
 */
@Mod(__PACK_CLASS__.MOD_ID)
public class __PACK_CLASS__ {
    public static final String MOD_ID = "__PACK_ID__";
    public static final Logger LOGGER = LogUtils.getLogger();

    public __PACK_CLASS__() {
        if (FMLEnvironment.dist == Dist.CLIENT) {
            // run-pack's single-player command listener; off unless run-pack set __PACK_UPPER___RCON.
            // Client only: DevRcon uses client classes, so it must never load on a dedicated server.
            MinecraftForge.EVENT_BUS.addListener(DevRcon::onServerStarted);
            MinecraftForge.EVENT_BUS.addListener(DevRcon::onServerStopping);
        }
        LOGGER.info("{} loaded", MOD_ID);
    }
}
