import json
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crisdev_provisioner as prov


class ProvisionerTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.db_master = os.path.join(self.tmp.name, "master.db")
        self.lic_master = os.path.join(self.tmp.name, "master.lic")
        self.json_master = os.path.join(self.tmp.name, "master_users.json")

        self.db_node = os.path.join(self.tmp.name, "node.db")
        self.lic_node = os.path.join(self.tmp.name, "node.lic")
        self.json_node = os.path.join(self.tmp.name, "node_users.json")

    def tearDown(self):
        self.tmp.cleanup()

    def test_validate_username_rejects_injection(self):
        with self.assertRaises(prov.ProvisionError):
            prov.validate_username("bad;rm -rf /")
        with self.assertRaises(prov.ProvisionError):
            prov.validate_username("root")
        self.assertEqual(prov.validate_username("carlos_vip1"), "carlos_vip1")

    def test_upsert_ssh_and_token_and_replicate_bundle(self):
        res_ssh = prov.upsert_user(
            {
                "username": "juanvip",
                "password": "PassWord123",
                "days": 30,
                "limit": 2,
                "user_type": "SSH",
                "notes": "Cliente VIP",
            },
            db_file=self.db_master,
            lic_file=self.lic_master,
            users_json_path=self.json_master,
            restart_services=False,
        )
        self.assertTrue(res_ssh["success"])
        self.assertEqual(res_ssh["username"], "juanvip")

        res_tok = prov.upsert_user(
            {
                "token": "TK-A1B2-C3D4-E5F6-1122",
                "days": 15,
                "limit": 1,
                "user_type": "TOKEN",
                "notes": "Xiaomi Redmi",
            },
            db_file=self.db_master,
            lic_file=self.lic_master,
            users_json_path=self.json_master,
            restart_services=False,
        )
        self.assertTrue(res_tok["success"])
        self.assertEqual(res_tok["username"], "A1B2C3D4E5F61122")
        self.assertEqual(res_tok["formatted_token"], "TK-A1B2-C3D4-E5F6-1122")

        # Export bundle from master and apply to secondary node
        bundle = prov.export_sync_bundle(
            db_file=self.db_master,
            lic_file=self.lic_master,
        )
        self.assertEqual(bundle["count"], 2)

        applied = prov.apply_sync_bundle(
            bundle,
            db_file=self.db_node,
            lic_file=self.lic_node,
            users_json_path=self.json_node,
        )
        self.assertTrue(applied["success"])
        self.assertEqual(applied["applied"], 2)
        self.assertEqual(applied["cert_fingerprint"], res_tok["cert_fingerprint"])

        node_users = prov.list_users_summary(db_file=self.db_node)
        self.assertEqual(len(node_users), 2)

        # Renew & lock & delete
        renew_res = prov.user_action(
            {"action": "renew", "username": "juanvip", "days": 10},
            db_file=self.db_master,
            lic_file=self.lic_master,
            users_json_path=self.json_master,
        )
        self.assertTrue(renew_res["success"])
        self.assertGreaterEqual(renew_res["days_remaining"], 39)

        del_res = prov.user_action(
            {"action": "delete", "username": "juanvip"},
            db_file=self.db_master,
            lic_file=self.lic_master,
            users_json_path=self.json_master,
        )
        self.assertTrue(del_res["success"])
        self.assertEqual(len(prov.list_users_summary(db_file=self.db_master)), 1)


if __name__ == "__main__":
    unittest.main()
