#!/usr/bin/env python3
"""Conservatively refuse a launch if existing resources could consume the free allowance."""
import json
import os
import subprocess
import sys


def listing(*args):
    result = subprocess.run(["oci", *args, "--all", "--output", "json"], check=True,
                            capture_output=True, text=True, timeout=120)
    data = json.loads(result.stdout)["data"]
    if not isinstance(data, list):
        raise ValueError("invalid OCI listing")
    return data


def check(tenancy, ad):
    compartments = listing("iam", "compartment", "list", "--compartment-id", tenancy,
                           "--compartment-id-in-subtree", "true", "--access-level", "ANY")
    ids = {tenancy}
    ids.update(c["id"] for c in compartments if c.get("lifecycle-state") != "DELETED")
    storage = 0
    for cid in sorted(ids):
        for instance in listing("compute", "instance", "list", "--compartment-id", cid):
            if instance.get("lifecycle-state") != "TERMINATED" and instance.get("shape") == "VM.Standard.A1.Flex":
                raise ValueError("an A1 instance already exists; free compute allocation requires review")
        volumes = listing("bv", "volume", "list", "--compartment-id", cid)
        volumes += listing("bv", "boot-volume", "list", "--compartment-id", cid, "--availability-domain", ad)
        for volume in volumes:
            if volume.get("lifecycle-state") == "TERMINATED":
                continue
            size = int(volume["size-in-gbs"])
            if size <= 0:
                raise ValueError("unknown volume size")
            storage += size
    if storage + 50 > 200:
        raise ValueError("insufficient Always Free volume allowance for a 50 GB boot volume")
    print(f"OK free allocation precheck; existing volume storage {storage} GB")


if __name__ == "__main__":
    try:
        check(os.environ["OCI_TENANCY_OCID"], sys.argv[1])
    except Exception as exc:
        print(f"ERROR free allocation precheck failed: {type(exc).__name__}: {exc}", file=sys.stderr)
        sys.exit(1)
