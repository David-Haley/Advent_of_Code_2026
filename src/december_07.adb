with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Strings.Fixed;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Ordered_Maps;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Indefinite_Doubly_Linked_Lists;
with Ada.Unchecked_Deallocation;
with Ada.Numerics.Big_Numbers.Big_Integers;
use Ada.Numerics.Big_Numbers.Big_Integers;
with Ada.Numerics.Big_Numbers.Big_Reals;
use Ada.Numerics.Big_Numbers.Big_Reals;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_07 is

   subtype Ordinates is Integer;
   type Coordinates is record
      X, Y : Ordinates;
   end record; -- Coordinates

   subtype Locations is Unbounded_String;

   type Instruction_Types is (Absolute, Relative, Between);
   type Instructions (Instruction_Type : Instruction_Types) is record
      case Instruction_Type is
         when Absolute =>
            null;
         when Relative =>
            Location       : Locations;
            Difference     : Coordinates;
         when Between =>
            Location_1, Location_2 : Locations;
      end case; -- Instruction_Type
   end record; -- Instructions

   package Instruction_Lists is new
     Ada.Containers.Indefinite_Doubly_Linked_Lists (Instructions);
   use Instruction_Lists;

   type Location_Elements is record
      Position : Coordinates := (0, 0);
      Valid_Position : Boolean := False;
      Instruction_List : Instruction_Lists.List :=
        Instruction_Lists.Empty_List;
   end record; -- Location_Elements

   package Location_Stores is new
     Ada.Containers.Ordered_Maps (Locations, Location_Elements);
   use Location_Stores;

   package Location_Lists is new Ada.Containers.Ordered_Sets (Locations);
   use Location_Lists;

   procedure Read_Input (Location_Store : out Location_Stores.Map) is

      --  Input lines take one of three forms:
      --     <Name> is at <x>,<y>
      --     <Name> is <dx>,<dy> from <Location>
      --     <Name> is between <Location_1> and <Location_2>
      --  Every name, whether the subject of a line or only referenced, has
      --  one entry in Location_Store. Each line's instruction is appended to
      --  its subject's Instruction_List.

      Is_Separator      : constant String := " is ";
      At_Prefix         : constant String := "at ";
      From_Separator    : constant String := " from ";
      Between_Prefix    : constant String := "between ";
      And_Separator     : constant String := " and ";

      function Get_Coordinates (Text : String) return Coordinates is
         --  Text of the form "x,y", either ordinate may carry a sign.

         Comma : constant Natural := Ada.Strings.Fixed.Index (Text, ",");

      begin -- Get_Coordinates
         if Comma = 0 then
            raise Data_Error with "Missing "","" in """ & Text & """";
         end if; -- Comma = 0
         return (X => Ordinates'Value (Text (Text'First .. Comma - 1)),
                 Y => Ordinates'Value (Text (Comma + 1 .. Text'Last)));
      end Get_Coordinates;

      function Starts_With (Text, Prefix : String) return Boolean is
        (Text'Length >= Prefix'Length and then
         Text (Text'First .. Text'First + Prefix'Length - 1) = Prefix);

      procedure Add_Name (Name : Locations) is
         --  Ensures that Name has an entry in Location_Store.

      begin -- Add_Name
         if not Contains (Location_Store, Name) then
            Insert (Location_Store, Name, Location_Elements'(others => <>));
         end if; -- not Contains (Location_Store, Name)
      end Add_Name;

      Input_File   : File_Type;
      Text         : Unbounded_String;

   begin -- Read_Input
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_07.txt");
      else
         Open (Input_File, In_File, Argument (1));
      end if; -- Argument_Count = 0
      Clear (Location_Store);
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         declare
            Line  : constant String := To_String (Text);
            Is_At : constant Natural :=
              Ada.Strings.Fixed.Index (Line, Is_Separator);
         begin
            if Is_At = 0 then
               raise Data_Error with "Missing """ & Is_Separator & """ in """
                 & Line & """";
            end if; -- Is_At = 0
            declare
               Name : constant Locations :=
                 To_Unbounded_String (Line (Line'First .. Is_At - 1));
               Rest : constant String :=
                 Line (Is_At + Is_Separator'Length .. Line'Last);
               From_At : constant Natural :=
                 Ada.Strings.Fixed.Index (Rest, From_Separator);
               And_At : constant Natural :=
                 Ada.Strings.Fixed.Index (Rest, And_Separator);
            begin
               Add_Name (Name);
               if Starts_With (Rest, At_Prefix) then
                  declare
                     Position : constant Coordinates := Get_Coordinates
                       (Rest (Rest'First + At_Prefix'Length .. Rest'Last));
                  begin
                     if Location_Store (Name).Valid_Position and then
                       Location_Store (Name).Position /= Position
                     then
                        raise Data_Error with "Conflicting position for "
                          & To_String (Name);
                     end if; -- Location_Store (Name).Valid_Position ...
                     Location_Store (Name).Position := Position;
                     Location_Store (Name).Valid_Position := True;
                     Location_Store (Name).Instruction_List.Append
                       (Instructions'(Instruction_Type => Absolute));
                  end;
               elsif Starts_With (Rest, Between_Prefix) and then And_At > 0
               then
                  declare
                     Location_1 : constant Locations := To_Unbounded_String
                       (Rest (Rest'First + Between_Prefix'Length
                        .. And_At - 1));
                     Location_2 : constant Locations := To_Unbounded_String
                       (Rest (And_At + And_Separator'Length .. Rest'Last));
                  begin
                     Add_Name (Location_1);
                     Add_Name (Location_2);
                     Location_Store (Name).Instruction_List.Append
                       (Instructions'(Instruction_Type => Between,
                                      Location_1 => Location_1,
                                      Location_2 => Location_2));
                  end;
               elsif From_At > 0 then
                  declare
                     Location : constant Locations := To_Unbounded_String
                       (Rest (From_At + From_Separator'Length .. Rest'Last));
                  begin
                     Add_Name (Location);
                     Location_Store (Name).Instruction_List.Append
                       (Instructions'(Instruction_Type => Relative,
                                      Location => Location,
                                      Difference => Get_Coordinates
                                        (Rest (Rest'First .. From_At - 1))));
                  end;
               else
                  raise Data_Error with "Unknown instruction """ & Line & """";
               end if; -- Starts_With (Rest, At_Prefix)
            end;
         end;
      end loop; -- not End_Of_File (Input_File)
      Close (Input_File);
   end Read_Input;

   function "+" (Left, Right : Coordinates) return Coordinates is
      ((Left.X + Right.X, Left.Y + Right.Y));

   function "-" (Left, Right : Coordinates) return Coordinates is
      ((Left.X - Right.X, Left.Y - Right.Y));

   function Middle (Left, Right : Coordinates) return Coordinates is
      (((Left.X + Right.X) / 2, (Left.Y + Right.Y) / 2));

   function Extend (Mid, Known : Coordinates) return Coordinates is
      (Mid + Mid - Known);

   procedure Solve_Jointly (Location_Store : in out Location_Stores.Map;
                            Unknown : in out Location_Lists.Set) is

      --  Solves all the relative and between instructions that still involve
      --  an unknown location as one linear system, by Gauss-Jordan
      --  elimination. Each instruction gives one equation:
      --     Relative : P (L) - P (Location) = Difference
      --     Between  : 2 P (L) - P (Location_1) - P (Location_2) = 0
      --  The X and Y ordinates share the coefficients and have separate
      --  right-hand sides. Known locations are moved to the right-hand side.
      --  A location is resolved when its pivot row has no other nonzero
      --  coefficient. Arithmetic is exact, using rational Big_Reals.

      package Variable_Maps is new
        Ada.Containers.Ordered_Maps (Locations, Positive);
      use Variable_Maps;

      type Matrices is array (Positive range <>, Positive range <>)
        of Big_Real;
      type Matrix_Pointers is access Matrices;
      procedure Free is new
        Ada.Unchecked_Deallocation (Matrices, Matrix_Pointers);

      Zero : constant Big_Real := To_Real (0);

      function Round (Value : Big_Real) return Ordinates is
         --  Nearest whole number, halves rounded up.

         Twice : constant Big_Integer :=
           2 * Numerator (Value) + Denominator (Value);
         Divisor : constant Big_Integer := 2 * Denominator (Value);
         Result : Big_Integer := Twice / Divisor; -- truncates towards zero

      begin -- Round
         if Twice < 0 and then Twice rem Divisor /= 0 then
            Result := Result - 1;
         end if; -- Twice < 0 and then Twice rem Divisor /= 0
         return To_Integer (Result);
      end Round;

      function Image (Value : Big_Integer) return String is
        (Ada.Strings.Fixed.Trim (To_String (Value), Ada.Strings.Left));

      function Image (Value : Big_Real) return String is
        (if Denominator (Value) = 1 then
            Image (Numerator (Value))
         else
            Image (Numerator (Value)) & "/" & Image (Denominator (Value)));

      function Involves_Unknown (Name : Locations;
                                 Instruction : Instructions) return Boolean
      is
        (case Instruction.Instruction_Type is
            when Absolute => False,
            when Relative =>
               Contains (Unknown, Name) or else
               Contains (Unknown, Instruction.Location),
            when Between =>
               Contains (Unknown, Name) or else
               Contains (Unknown, Instruction.Location_1) or else
               Contains (Unknown, Instruction.Location_2));

      Variable_Map : Variable_Maps.Map;
      Variables : Natural := 0;
      Equations : Natural := 0;

   begin -- Solve_Jointly
      for Name of Unknown loop
         Variables := Variables + 1;
         Insert (Variable_Map, Name, Variables);
      end loop; -- Name of Unknown
      for L in Iterate (Location_Store) loop
         for I of Element (L).Instruction_List loop
            if Involves_Unknown (Key (L), I) then
               Equations := Equations + 1;
            end if; -- Involves_Unknown (Key (L), I)
         end loop; -- I of Element (L).Instruction_List
      end loop; -- L in Iterate (Location_Store)
      if Variables = 0 or else Equations = 0 then
         return;
      end if; -- Variables = 0 or Equations = 0
      declare
         Rhs_X : constant Positive := Variables + 1;
         Rhs_Y : constant Positive := Variables + 2;
         A : Matrix_Pointers :=
           new Matrices'[1 .. Equations => [1 .. Rhs_Y => Zero]];
         Pivot_Row : array (1 .. Variables) of Natural := [others => 0];
         Row : Positive := 1;

         procedure Add_Term (Row : Positive;
                             Name : Locations;
                             Weight : Integer) is
            --  Adds Weight * P (Name) to the left-hand side of Row, or moves
            --  it to the right-hand side if the position of Name is known.

         begin -- Add_Term
            if Contains (Variable_Map, Name) then
               A (Row, Variable_Map (Name)) :=
                 A (Row, Variable_Map (Name)) + To_Real (Weight);
            else
               A (Row, Rhs_X) := A (Row, Rhs_X) -
                 To_Real (Weight * Location_Store (Name).Position.X);
               A (Row, Rhs_Y) := A (Row, Rhs_Y) -
                 To_Real (Weight * Location_Store (Name).Position.Y);
            end if; -- Contains (Variable_Map, Name)
         end Add_Term;

      begin
         --  Build the equations
         for L in Iterate (Location_Store) loop
            for I of Element (L).Instruction_List loop
               if Involves_Unknown (Key (L), I) then
                  case I.Instruction_Type is
                     when Absolute =>
                        null;
                     when Relative =>
                        Add_Term (Row, Key (L), 1);
                        Add_Term (Row, I.Location, -1);
                        A (Row, Rhs_X) :=
                          A (Row, Rhs_X) + To_Real (I.Difference.X);
                        A (Row, Rhs_Y) :=
                          A (Row, Rhs_Y) + To_Real (I.Difference.Y);
                     when Between =>
                        Add_Term (Row, Key (L), 2);
                        Add_Term (Row, I.Location_1, -1);
                        Add_Term (Row, I.Location_2, -1);
                  end case; -- I.Instruction_Type
                  Row := Row + 1;
               end if; -- Involves_Unknown (Key (L), I)
            end loop; -- I of Element (L).Instruction_List
         end loop; -- L in Iterate (Location_Store)
         --  Gauss-Jordan elimination. Arithmetic is exact so any nonzero
         --  pivot will do; zero entries are skipped to save work.
         Row := 1;
         for Col in 1 .. Variables loop
            exit when Row > Equations;
            declare
               Best : Natural := 0;
               Pivot, Factor, Temporary : Big_Real;
            begin
               for R in Row .. Equations loop
                  if A (R, Col) /= Zero then
                     Best := R;
                     exit;
                  end if; -- A (R, Col) /= Zero
               end loop; -- R in Row .. Equations
               if Best > 0 then
                  if Best /= Row then
                     for C in 1 .. Rhs_Y loop
                        Temporary := A (Row, C);
                        A (Row, C) := A (Best, C);
                        A (Best, C) := Temporary;
                     end loop; -- C in 1 .. Rhs_Y
                  end if; -- Best /= Row
                  Pivot := A (Row, Col);
                  for C in Col .. Rhs_Y loop
                     if A (Row, C) /= Zero then
                        A (Row, C) := A (Row, C) / Pivot;
                     end if; -- A (Row, C) /= Zero
                  end loop; -- C in Col .. Rhs_Y
                  for R in 1 .. Equations loop
                     if R /= Row and then A (R, Col) /= Zero then
                        Factor := A (R, Col);
                        for C in Col .. Rhs_Y loop
                           if A (Row, C) /= Zero then
                              A (R, C) := A (R, C) - Factor * A (Row, C);
                           end if; -- A (Row, C) /= Zero
                        end loop; -- C in Col .. Rhs_Y
                     end if; -- R /= Row and then A (R, Col) /= Zero
                  end loop; -- R in 1 .. Equations
                  Pivot_Row (Col) := Row;
                  Row := Row + 1;
               end if; -- Best > 0
            end;
         end loop; -- Col in 1 .. Variables
         --  Read the resolved locations
         for V in Iterate (Variable_Map) loop
            declare
               Col : constant Positive := Element (V);
               R : constant Natural := Pivot_Row (Col);
            begin
               if R > 0 and then
                 (for all C in 1 .. Variables =>
                    C = Col or else A (R, C) = Zero)
               then
                  declare
                     X : constant Big_Real := A (R, Rhs_X);
                     Y : constant Big_Real := A (R, Rhs_Y);
                  begin
                     if Denominator (X) /= 1 or else Denominator (Y) /= 1
                     then
                        Put_Line ("Warning: " & To_String (Key (V)) &
                                    " solved to a fractional position (" &
                                    Image (X) & ", " & Image (Y) & ")");
                     end if; -- Denominator (X) /= 1 or else ...
                     Location_Store (Key (V)).Position :=
                       (Round (X), Round (Y));
                     Location_Store (Key (V)).Valid_Position := True;
                     Exclude (Unknown, Key (V));
                  end;
               end if; -- R > 0 and then ...
            end;
         end loop; -- V in Iterate (Variable_Map)
         Free (A);
      end;
   end Solve_Jointly;

   procedure Update (Location_Store : in out Location_Stores.Map) is

      Unknown : Location_Lists.Set := Location_Lists.Empty_Set;

      procedure Propagate is
         --  Resolves locations one instruction at a time until no further
         --  progress is made.

         Previous : Count_Type;

      begin -- Propagate
         loop -- until empty Unknown
            Previous := Length (Unknown);
            for L in Iterate (Location_Store) loop
               for I of Element (L).Instruction_List loop
                  case I.Instruction_Type is
                     when Absolute =>
                        null;
                     when Relative =>
                        if not Element (L).Valid_Position and then
                          Location_Store (I.Location).Valid_Position
                        then
                           Location_Store (L).Position :=
                             I.Difference +
                             Location_Store (I.Location).Position;
                           Location_Store (L).Valid_Position := True;
                           Exclude (Unknown, Key (L));
                        elsif Element (L).Valid_Position and then
                          not Location_Store (I.Location).Valid_Position
                        then
                           Location_Store (I.Location).Position :=
                             Location_Store (L).Position - I.Difference;
                           Location_Store (I.Location).Valid_Position := True;
                           Exclude (Unknown, I.Location);
                        end if; -- not Element (L).Valid_Position and then ...
                     when Between =>
                        if not Element (L).Valid_Position and then
                          Location_Store (I.Location_1).Valid_Position and then
                          Location_Store (I.Location_2).Valid_Position
                        then
                           Location_Store (L).Position :=
                             Middle (Location_Store (I.Location_1).Position,
                                     Location_Store (I.Location_2).Position);
                           Location_Store (L).Valid_Position := True;
                           Exclude (Unknown, Key (L));
                        elsif Element (L).Valid_Position and then
                          not Location_Store (I.Location_1).Valid_Position
                          and then Location_Store (I.Location_2).Valid_Position
                        then
                           Location_Store (I.Location_1).Position :=
                             Extend (Element (L).Position,
                                     Location_Store (I.Location_2).Position);
                           Location_Store (I.Location_1).Valid_Position :=
                             True;
                           Exclude (Unknown, I.Location_1);
                        elsif Element (L).Valid_Position and then
                          Location_Store (I.Location_1).Valid_Position and then
                          not Location_Store (I.Location_2).Valid_Position
                        then
                           Location_Store (I.Location_2).Position :=
                             Extend (Element (L).Position,
                                     Location_Store (I.Location_1).Position);
                           Location_Store (I.Location_2).Valid_Position :=
                             True;
                           Exclude (Unknown, I.Location_2);
                        end if; -- not Element (L).Valid_Position and then ...
                  end case; -- I.Instruction_Type
               end loop; -- I of Element (L).Instruction_List
            end loop; -- L in Iterate (Location_Store)
            exit when Is_Empty (Unknown) or else Previous = Length (Unknown);
            --  No progress was made in a full scan of instructions. In the
            --  example "G is +0,-0 from H" as there are no other references to
            --  G and H it is not possible to resolve the position of either G
            --  or H.
         end loop; -- until empty Unknown
      end Propagate;

   begin -- Update
      for L in Iterate (Location_Store) loop
         if not Element (L).Valid_Position then
            Insert (Unknown, Key (L));
         end if; -- not Element (L).Valid_Position
      end loop; -- L in Iterate (Location_Store)
      Propagate;
      if not Is_Empty (Unknown) then
         --  Some locations can only be resolved by combining instructions.
         Solve_Jointly (Location_Store, Unknown);
         Propagate;
      end if; -- not Is_Empty (Unknown)
      Put_Line ("Unresolved Locations : " & Unknown'Img);
   end Update;

   Location_Store : Location_Stores.Map;
   Shovel : constant Unbounded_String := To_Unbounded_String ("SHOVEL");
   X : constant Unbounded_String := To_Unbounded_String ("X");

begin -- December_07
   Read_Input (Location_Store);
   Update (Location_Store);
   Put_Line ("Part One :" & Location_Store (Shovel).Position'Img);
   Put_CPU_Time;
   if Contains (Location_Store, X) then
      Put_Line ("Part Two :" & Location_Store (X).Position'Img);
      Put_CPU_Time;
   else
      Put_Line ("there is no """ & To_String (X) & """ in input");
   end if; -- Contains (Location_Store, X)
end December_07;
