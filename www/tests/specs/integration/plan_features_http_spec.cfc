component extends="tests.support.integration_spec" {

    function run() {
        describe("Saving plan features in Sysadmin", () => {
            afterEach(() => {
                if (structKeyExists(variables, "groupID")) {
                    queryExecute(
                        options = {datasource: application.datasource},
                        params = {id: {type: "integer", value: variables.groupID}},
                        sql = "DELETE FROM plan_groups WHERE intPlanGroupID = :id"
                    );
                }
                if (structKeyExists(variables, "featureID")) {
                    queryExecute(
                        options = {datasource: application.datasource},
                        params = {id: {type: "integer", value: variables.featureID}},
                        sql = "DELETE FROM plan_features WHERE intPlanFeatureID = :id"
                    );
                }
            });

            it("saves checked and unchecked features from a form with CSRF and context fields", () => {
                local.admin = variables.fixtures.createUser(customerID = variables.fixtures.createCustomer(), sysAdmin = true, superAdmin = true);
                queryExecute(
                    options = {datasource: application.datasource, result: "local.groupInsert"},
                    sql = "INSERT INTO plan_groups (strGroupName, intPrio) VALUES ('TestBox feature group', 1)"
                );
                variables.groupID = local.groupInsert.generatedKey;
                queryExecute(
                    options = {datasource: application.datasource, result: "local.planInsert"},
                    params = {groupID: {type: "integer", value: variables.groupID}},
                    sql = "INSERT INTO plans (intPlanGroupID, strPlanName, intPrio) VALUES (:groupID, 'TestBox plan', 1)"
                );
                local.planID = local.planInsert.generatedKey;
                queryExecute(
                    options = {datasource: application.datasource, result: "local.featureInsert"},
                    sql = "INSERT INTO plan_features (strFeatureName, intPrio) VALUES ('TestBox feature', 1)"
                );
                variables.featureID = local.featureInsert.generatedKey;

                local.probe = "http://127.0.0.1/tests/support/organization_flow_probe.cfm?route=";
                local.featureRoute = "sysadmin/plan/edit/" & local.planID;
                local.featureTab = "/" & local.featureRoute & "?tab=features";
                cfhttp(url = local.probe & local.featureRoute & "&tab=features&userID=" & local.admin.userID,
                    redirect = false, timeout = 40, result = "local.page");
                expect(local.page.statusCode).toInclude("200", left(local.page.fileContent, 400));
                expect(local.page.fileContent).toInclude('name="checkmark_' & variables.featureID & '"');

                local.cookies = local.page.responseHeader["Set-Cookie"] ?: [];
                if (!isArray(local.cookies)) local.cookies = [local.cookies];
                local.cookiePairs = [];
                loop array=local.cookies item="local.cookie" {
                    arrayAppend(local.cookiePairs, listFirst(local.cookie, ";"));
                }
                local.fields = {edit_features: local.planID, unrelated_field: "ignored"};
                loop list="csrf_token,context_token" item="local.field" {
                    local.match = reFind('name="' & local.field & '" value="([^"]*)"', local.page.fileContent, 1, true);
                    expect(local.match.len[1]).toBeGT(0);
                    local.fields[local.field] = mid(local.page.fileContent, local.match.pos[2], local.match.len[2]);
                }

                local.fields["checkmark_" & variables.featureID] = "on";
                local.fields["text_" & variables.featureID] = "Included";
                local.saved = submit(local.probe, local.fields, local.cookiePairs);
                expect(local.saved.statusCode).toInclude("302", left(local.saved.fileContent, 500));
                expect(local.saved.responseHeader.Location).toInclude(local.featureTab);
                local.assignment = readAssignment(local.planID);
                expect(local.assignment.recordCount).toBe(1);
                expect(local.assignment.blnCheckmark[1]).toBe(1);
                expect(local.assignment.strValue[1]).toBe("Included");

                structDelete(local.fields, "checkmark_" & variables.featureID);
                local.fields["text_" & variables.featureID] = "";
                local.saved = submit(local.probe, local.fields, local.cookiePairs);
                expect(local.saved.statusCode).toInclude("302", left(local.saved.fileContent, 500));
                local.assignment = readAssignment(local.planID);
                expect(local.assignment.recordCount).toBe(1);
                expect(local.assignment.blnCheckmark[1]).toBe(0);
                expect(local.assignment.strValue[1]).toBe("");
            });
        });
    }

    private struct function submit(required string probe, required struct fields, required array cookies) {
        cfhttp(url = arguments.probe & "sysadm/plans", method = "post", redirect = false, timeout = 40, result = "local.response") {
            cfhttpparam(type = "header", name = "Cookie", value = arrayToList(arguments.cookies, "; "));
            loop collection=arguments.fields key="local.field" {
                cfhttpparam(type = "formfield", name = local.field, value = arguments.fields[local.field]);
            }
        }
        return local.response;
    }

    private query function readAssignment(required numeric planID) {
        return queryExecute(
            options = {datasource: application.datasource},
            params = {
                planID: {type: "integer", value: arguments.planID},
                featureID: {type: "integer", value: variables.featureID}
            },
            sql = "SELECT blnCheckmark, strValue FROM plans_plan_features WHERE intPlanID = :planID AND intPlanFeatureID = :featureID"
        );
    }
}
