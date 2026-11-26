# ./vendor/bin/behat -c tests/Integration/Behaviour/behat.yml -s product --tags add-attribute-to-existing-combinations
@restore-products-before-feature
@clear-cache-before-feature
@product-combination
@add-attribute-to-existing-combinations
Feature: Add an attribute to the existing combinations of a product in Back Office (BO)
  As an employee
  I need to be able to add a new attribute group to existing combinations without recreating them

  Background:
    Given language with iso code "en" is the default one
    And attribute group "Size" named "Size" in en language exists
    And attribute group "Color" named "Color" in en language exists
    And attribute group "Dimension" named "Dimension" in en language exists
    And attribute "S" named "S" in en language exists
    And attribute "M" named "M" in en language exists
    And attribute "White" named "White" in en language exists
    And attribute "Blue" named "Blue" in en language exists
    And attribute "Red" named "Red" in en language exists
    And attribute "40x60cm" named "40x60cm" in en language exists

  Scenario: Add a new attribute group to existing combinations and generate the missing ones
    Given I add product "product1" with following information:
      | name[en-US] | universal T-shirt |
      | type        | combinations      |
    And I generate combinations for product product1 using following attributes:
      | Size | [S,M] |
    And product "product1" should have following combinations:
      | id reference | combination name | reference | attributes | impact on price | quantity | is default |
      | product1S    | Size - S         |           | [Size:S]   | 0               | 0        | true       |
      | product1M    | Size - M         |           | [Size:M]   | 0               | 0        | false      |
    And I update combination "product1S" with following values:
      | reference       | ref-S |
      | impact on price | 5     |
    And I update combination "product1S" stock with following details:
      | delta quantity | 10 |
    When I add attribute "Red" to existing combinations of product product1
    Then product "product1" should have following combinations:
      | id reference | combination id | combination name      | reference | attributes         | impact on price | quantity | is default |
      |              | product1S      | Size - S, Color - Red | ref-S     | [Size:S,Color:Red] | 5               | 10       | true       |
      |              | product1M      | Size - M, Color - Red |           | [Size:M,Color:Red] | 0               | 0        | false      |
    When I generate combinations for product product1 using following attributes:
      | Size  | [S,M]      |
      | Color | [Red,Blue] |
    Then product "product1" should have following combinations:
      | id reference  | combination id | combination name       | reference | attributes          | impact on price | quantity | is default |
      |               | product1S      | Size - S, Color - Red  | ref-S     | [Size:S,Color:Red]  | 5               | 10       | true       |
      |               | product1M      | Size - M, Color - Red  |           | [Size:M,Color:Red]  | 0               | 0        | false      |
      | product1SBlue |                | Size - S, Color - Blue |           | [Size:S,Color:Blue] | 0               | 0        | false      |
      | product1MBlue |                | Size - M, Color - Blue |           | [Size:M,Color:Blue] | 0               | 0        | false      |
    And product product1 default combination should be "product1S"
    And product "product1" should have the following list of attribute groups:
      | name[en-US] | public_name[en-US] | is_color_group | group_type | position | reference |
      | Size        | Size               | false          | select     | 0        | Size      |
      | Color       | Color              | true           | color      | 1        | Color     |

  Scenario: Combinations which already have a value in the attribute group are left unchanged
    Given I add product "product2" with following information:
      | name[en-US] | universal T-shirt |
      | type        | combinations      |
    And I generate combinations for product product2 using following attributes:
      | Size  | [S]     |
      | Color | [White] |
    And I generate combinations for product product2 using following attributes:
      | Size | [M] |
    And product "product2" should have following combinations:
      | id reference   | combination name        | reference | attributes           | impact on price | quantity | is default |
      | product2SWhite | Size - S, Color - White |           | [Size:S,Color:White] | 0               | 0        | true       |
      | product2M      | Size - M                |           | [Size:M]             | 0               | 0        | false      |
    When I add attribute "Red" to existing combinations of product product2
    Then product "product2" should have following combinations:
      | id reference | combination id | combination name        | reference | attributes           | impact on price | quantity | is default |
      |              | product2SWhite | Size - S, Color - White |           | [Size:S,Color:White] | 0               | 0        | true       |
      |              | product2M      | Size - M, Color - Red   |           | [Size:M,Color:Red]   | 0               | 0        | false      |

  Scenario: Existing combinations cannot get the attributes of another combination
    Given I add product "product3" with following information:
      | name[en-US] | universal T-shirt |
      | type        | combinations      |
    And I generate combinations for product product3 using following attributes:
      | Size | [S] |
    And I generate combinations for product product3 using following attributes:
      | Size  | [S]   |
      | Color | [Red] |
    And product "product3" should have following combinations:
      | id reference | combination name      | reference | attributes         | impact on price | quantity | is default |
      | product3S    | Size - S              |           | [Size:S]           | 0               | 0        | true       |
      | product3SRed | Size - S, Color - Red |           | [Size:S,Color:Red] | 0               | 0        | false      |
    When I add attribute "Red" to existing combinations of product product3
    Then I should get error that the existing combinations would get the attributes of another combination
    And product "product3" should have following combinations:
      | id reference | combination id | combination name      | reference | attributes         | impact on price | quantity | is default |
      |              | product3S      | Size - S              |           | [Size:S]           | 0               | 0        | true       |
      |              | product3SRed   | Size - S, Color - Red |           | [Size:S,Color:Red] | 0               | 0        | false      |

  Scenario: Attributes can only be added to combinations of a product with combinations type
    Given I add product "product4" with following information:
      | name[en-US] | universal T-shirt |
      | type        | standard          |
    When I add attribute "Red" to existing combinations of product product4
    Then I should get error that this action is allowed for combinations product only

  Scenario: Attributes cannot be added when the combinations do not all use the same attribute groups
    Given I add product "product5" with following information:
      | name[en-US] | universal T-shirt |
      | type        | combinations      |
    And I generate combinations for product product5 using following attributes:
      | Size | [S] |
    And I generate combinations for product product5 using following attributes:
      | Size      | [M]       |
      | Dimension | [40x60cm] |
    And product "product5" should have following combinations:
      | id reference    | combination name              | reference | attributes                 | impact on price | quantity | is default |
      | product5S       | Size - S                      |           | [Size:S]                   | 0               | 0        | true       |
      | product5M4060cm | Size - M, Dimension - 40x60cm |           | [Size:M,Dimension:40x60cm] | 0               | 0        | false      |
    When I add attribute "Red" to existing combinations of product product5
    Then I should get error that the existing combinations do not all use the same attribute groups
    And product "product5" should have following combinations:
      | id reference | combination id  | combination name              | reference | attributes                 | impact on price | quantity | is default |
      |              | product5S       | Size - S                      |           | [Size:S]                   | 0               | 0        | true       |
      |              | product5M4060cm | Size - M, Dimension - 40x60cm |           | [Size:M,Dimension:40x60cm] | 0               | 0        | false      |
