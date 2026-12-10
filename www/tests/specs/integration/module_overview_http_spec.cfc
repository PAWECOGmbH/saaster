component extends="tests.support.integration_spec" {
    function run() {
        describe("Customer module overview", () => {
            it("renders booked modules with and without booking dates", () => {
                local.customerID = variables.fixtures.createCustomer(companyName="Module overview test");
                local.user = variables.fixtures.createUser(customerID=local.customerID, admin=true);
                local.undated = variables.fixtures.createModule(name="Undated booking");
                local.dated = variables.fixtures.createModule(name="Dated booking");

                queryExecute(
                    options = {datasource: application.datasource},
                    params = {moduleIDs: {type: "integer", value: "#local.undated#,#local.dated#", list: true}},
                    sql = "INSERT INTO modules_prices (intModuleID, intCurrencyID)
                        SELECT modules.intModuleID, currencies.intCurrencyID FROM modules CROSS JOIN currencies
                        WHERE modules.intModuleID IN (:moduleIDs) AND currencies.blnActive = 1"
                );
                variables.fixtures.createBooking(customerID=local.customerID, moduleID=local.undated,
                    recurring="test", status="test");
                variables.fixtures.createBooking(customerID=local.customerID, moduleID=local.dated, status="active",
                    startDate="2024-03-11", endDate=dateFormat(dateAdd("d", 30, now()), "yyyy-mm-dd"));

                cfhttp(
                    url="http://127.0.0.1/tests/support/organization_flow_probe.cfm?route=account-settings/modules&language=en&userID=" & local.user.userID,
                    method="get", redirect=false, timeout=30, result="local.page"
                );

                expect(local.page.statusCode).toInclude("200");
                expect(local.page.fileContent).toInclude("Undated booking");
                expect(local.page.fileContent).toInclude("Dated booking");
                local.bookedOn = application.objLanguage.getTrans("txtBookedOn", "en");
                expect(find(local.bookedOn, local.page.fileContent)).toBeGT(0);
                expect(find(local.bookedOn, local.page.fileContent, find(local.bookedOn, local.page.fileContent) + len(local.bookedOn))).toBe(0);
            });
        });
    }
}
