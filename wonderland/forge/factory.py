from pathlib import Path

from wonderland.forge.builders import PolicyPipeline, RootFSPipeline
from wonderland.forge.pipeline import ForgePipeline


class ForgeFactory:
    _registry: dict[str, type[ForgePipeline]] = {
        "rootfs": RootFSPipeline,
        "policy": PolicyPipeline,
    }

    @classmethod
    def register(cls, name: str, pipeline_cls: type[ForgePipeline]) -> None:
        """Register a new custom build pipeline class."""
        cls._registry[name] = pipeline_cls

    @classmethod
    def create(cls, pipeline_type: str, rootfs_dir: Path | None = None) -> ForgePipeline:
        """Instantiate and return the requested build pipeline."""
        pipeline_cls = cls._registry.get(pipeline_type)
        if not pipeline_cls:
            raise ValueError(
                f"Unknown Forge pipeline type: '{pipeline_type}'. Supported: {list(cls._registry.keys())}"
            )
        return pipeline_cls(rootfs_dir=rootfs_dir)
