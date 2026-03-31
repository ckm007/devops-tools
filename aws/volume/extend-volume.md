# 🧾 Extend EC2 Volume (Manual Method)

## 🧠 Scenario

You have:

-   Increased EBS volume size from AWS Console / CLI\
-   Now need to **extend partition and filesystem inside the EC2
    instance**

------------------------------------------------------------------------

## 🔍 Step 1: Verify Volume Extension (AWS Side)

1.  Go to **EC2 → Volumes**
2.  Select your volume
3.  Ensure:
    -   ✅ New size is reflected\
    -   ✅ State is `in-use` or `optimizing`

> ℹ️ You can proceed even if the state shows **optimizing**

------------------------------------------------------------------------

## 🔌 Step 2: Connect to EC2

``` bash
# Amazon Linux
ssh ec2-user@<your-ip>

# Ubuntu
ssh ubuntu@<your-ip>
```

------------------------------------------------------------------------

## 🔍 Step 3: Identify Disk & Partition

``` bash
lsblk
```

### Example Output:

``` bash
NAME         MAJ:MIN RM SIZE RO TYPE MOUNTPOINT
nvme0n1      259:0    0 100G  0 disk
└─nvme0n1p1  259:1    0  50G  0 part /
```

### Interpretation:

-   Disk size = **100G**
-   Partition size = **50G** ❌ (needs expansion)

------------------------------------------------------------------------

## 📊 Step 4: Check Filesystem Type

``` bash
df -T /
```

### Example:

``` bash
Filesystem     Type  Size  Used Avail Mounted on
/dev/nvme0n1p1 xfs    50G   ...
```

### Notes:

-   `xfs` → Default in Amazon Linux\
-   `ext4` → Common in Ubuntu

------------------------------------------------------------------------

## 📦 Step 5: Install Required Tools

### Amazon Linux / RHEL:

``` bash
sudo yum install -y cloud-utils-growpart
```

### Ubuntu:

``` bash
sudo apt update
sudo apt install -y cloud-guest-utils
```

------------------------------------------------------------------------

## 🔧 Step 6: Expand Partition

### Command Format:

``` bash
sudo growpart <disk> <partition-number>
```

### Examples:

#### NVMe-based instances:

``` bash
sudo growpart /dev/nvme0n1 1
```

#### Xen-based instances:

``` bash
sudo growpart /dev/xvda 1
```

> ✅ This expands the partition to use full disk size

------------------------------------------------------------------------

## 📂 Step 7: Resize Filesystem

### If filesystem is **XFS**:

``` bash
sudo xfs_growfs /
```

### If filesystem is **EXT4**:

``` bash
sudo resize2fs /dev/nvme0n1p1
```

------------------------------------------------------------------------

## ✅ Step 8: Verify

``` bash
df -h /
```

> 🎯 You should now see the updated disk size (e.g., 100G)

------------------------------------------------------------------------

## 🔥 Full Example Workflow

``` bash
lsblk
df -T /
sudo growpart /dev/nvme0n1 1
sudo xfs_growfs /
df -h /
```

------------------------------------------------------------------------

## ⚠️ Common Issues

  -----------------------------------------------------------------------------------
  Issue                                Cause                     Fix
  ------------------------------------ ------------------------- --------------------
  `growpart: command not found`        Missing package           Install Step 5

  `NOCHANGE: partition already full`   Partition already         Only resize
                                       expanded                  filesystem

  Wrong device                         Misidentified disk        Re-check using
                                                                 `lsblk`

  Permission denied                    Missing sudo              Use `sudo`
  -----------------------------------------------------------------------------------

------------------------------------------------------------------------

## 🧠 Best Practices

-   Always take **snapshot before resizing (production)**\
-   No reboot required (online operation)\
-   Works with:
    -   gp2 / gp3\
    -   io1 / io2

------------------------------------------------------------------------

## 🏁 Summary

1.  Extend volume in AWS\
2.  SSH into EC2\
3.  Run:
    -   `lsblk`
    -   `growpart`
    -   `xfs_growfs` / `resize2fs`

------------------------------------------------------------------------

🚀 Your EC2 volume is now successfully extended!
