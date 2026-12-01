// crates/wonderland-spark/src/config.rs
use anyhow::{ensure, Context, Result};
use serde::Deserialize;
use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};

#[derive(Debug, Deserialize)]
pub struct SparkConfig {
    pub spark: SparkMeta,
    pub compute: ComputeSpec,
    pub image: ImageSpec,
    pub network: NetworkSpec,
    pub vsock: VsockSpec,
    pub mounts: MountsSpec,
    pub container_runtime: ContainerRuntimeSpec,
}

#[derive(Debug, Deserialize)]
pub struct SparkMeta {
    pub name: String,
    pub veil: String,
    pub node: String,
}

#[derive(Debug, Deserialize)]
pub struct ComputeSpec {
    pub vcpus: u32,
    pub memory_mib: u64,
}

#[derive(Debug, Deserialize)]
pub struct ImageSpec {
    pub distro: String,
    pub arch: String,
    pub kernel_path: PathBuf,
    pub initrd_path: PathBuf,
    pub rootfs_path: PathBuf,
    pub cmdline: String,
}

#[derive(Debug, Deserialize)]
pub struct PortForward {
    pub host_ip: String,
    pub host_port: u16,
    pub guest_port: u16,
}

#[derive(Debug, Deserialize)]
pub struct NetworkSpec {
    pub mode: String,
    pub gvproxy_bin: PathBuf,
    pub vfkit_bin: PathBuf,
    pub mac_address: String,
    pub port_forwards: Vec<PortForward>,
}

#[derive(Debug, Deserialize)]
pub struct VsockSpec {
    pub enabled: bool,
    pub agent_port: u32,
}

#[derive(Debug, Deserialize)]
pub struct VirtioShare {
    pub tag: String,
    pub host_path: PathBuf,
    pub mount_point: String,
    pub read_only: bool,
}

#[derive(Debug, Deserialize)]
pub struct MountsSpec {
    pub shares: Vec<VirtioShare>,
}

#[derive(Debug, Deserialize)]
pub struct ContainerRuntimeSpec {
    pub engine: String,
    pub cli: String,
}

impl SparkConfig {
    pub fn load(path: &Path) -> Result<Self> {
        let raw = fs::read_to_string(path)
            .with_context(|| format!("failed reading spark config at {}", path.display()))?;
        let cfg: Self = toml::from_str(&raw)
            .with_context(|| format!("failed parsing TOML in {}", path.display()))?;
        cfg.validate()?;
        Ok(cfg)
    }

    pub fn validate(&self) -> Result<()> {
        ensure!(self.compute.vcpus >= 1, "vcpus must be >= 1");
        ensure!(self.compute.memory_mib >= 512, "memory_mib must be >= 512");
        ensure!(
            self.image.arch == "arm64" || self.image.arch == "aarch64",
            "expected arm64/aarch64 guest architecture, got {}",
            self.image.arch
        );
        ensure!(
            self.image.distro.starts_with("debian:") && self.image.distro.ends_with("-slim"),
            "guest distro must be a Debian Slim image, got {}",
            self.image.distro
        );
        ensure!(
            self.network.mode == "gvproxy",
            "unsupported network mode '{}'; expected 'gvproxy'",
            self.network.mode
        );
        ensure!(
            self.container_runtime.engine == "containerd",
            "unsupported container engine '{}'; expected 'containerd'",
            self.container_runtime.engine
        );
        ensure!(
            self.container_runtime.cli == "nerdctl",
            "unsupported container cli '{}'; expected 'nerdctl'",
            self.container_runtime.cli
        );

        let mut seen_ports = HashSet::new();
        for pf in &self.network.port_forwards {
            ensure!(
                !pf.host_ip.trim().is_empty(),
                "port_forward host_ip must not be empty"
            );
            ensure!(pf.guest_port >= 1, "port_forward guest_port must be >= 1");
            ensure!(
                seen_ports.insert(pf.host_port),
                "duplicate host_port {} in port_forwards",
                pf.host_port
            );
        }

        for share in &self.mounts.shares {
            ensure!(
                !share.tag.trim().is_empty(),
                "virtiofs share tag must not be empty"
            );
            ensure!(
                share.mount_point.starts_with('/'),
                "virtiofs mount_point must be an absolute path: {}",
                share.mount_point
            );
            ensure!(
                share.host_path.exists(),
                "virtiofs host_path does not exist: {}",
                share.host_path.display()
            );
            let _ = share.read_only;
        }
        Ok(())
    }
}
